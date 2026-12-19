"""SQLite-backed API for private habit tracking."""

import hashlib
import os
from datetime import datetime, timezone
from typing import Annotated
from uuid import uuid4

from fastapi import Depends, FastAPI, Header, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import ForeignKey, String, create_engine, event, func, select, text, update
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column, relationship

DATABASE_URL = os.getenv("ADDICTION_TRACKER_DATABASE_URL", "sqlite:///./addiction_tracker.sqlite3")
engine = create_engine(DATABASE_URL)


@event.listens_for(engine, "connect")
def enable_foreign_keys(connection, _):
    cursor = connection.cursor()
    cursor.execute("PRAGMA foreign_keys=ON")
    cursor.close()


class Base(DeclarativeBase):
    pass


class Habit(Base):
    __tablename__ = "habits"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    owner: Mapped[str] = mapped_column(String(64), index=True)
    name: Mapped[str] = mapped_column(String(80))
    category: Mapped[str] = mapped_column(String(40))
    started_at: Mapped[int]
    cost_per_day_cents: Mapped[int]
    motivation: Mapped[str] = mapped_column(default="")
    resets: Mapped[list["Reset"]] = relationship(
        cascade="all, delete-orphan", order_by="Reset.ended_at"
    )


class Reset(Base):
    __tablename__ = "resets"

    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    habit_id: Mapped[str] = mapped_column(ForeignKey("habits.id", ondelete="CASCADE"), index=True)
    started_at: Mapped[int]
    ended_at: Mapped[int]


def now() -> int:
    return int(datetime.now(timezone.utc).timestamp())


def get_session():
    with Session(engine) as session:
        yield session


def get_owner(authorization: Annotated[str | None, Header()] = None) -> str:
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(401, "A private access token is required")
    token = authorization.removeprefix("Bearer ")
    if len(token) < 32 or len(token) > 256:
        raise HTTPException(401, "Invalid access token")
    return hashlib.sha256(token.encode()).hexdigest()


class HabitInput(BaseModel):
    name: str = Field(min_length=1, max_length=80, pattern=r"\S")
    category: str = Field(default="custom", max_length=40)
    started_at: int = Field(ge=0)
    cost_per_day_cents: int = Field(default=0, ge=0, le=10_000_000)
    motivation: str = Field(default="", max_length=1000)


class ResetInput(BaseModel):
    ended_at: int = Field(ge=0)


class ResetOutput(BaseModel):
    id: str
    started_at: int
    ended_at: int
    model_config = {"from_attributes": True}


class HabitOutput(HabitInput):
    id: str
    resets: list[ResetOutput]
    model_config = {"from_attributes": True}


Base.metadata.create_all(engine)
app = FastAPI(title="AddictionTracker", version="0.1.0")
DB = Annotated[Session, Depends(get_session)]
Owner = Annotated[str, Depends(get_owner)]


def find_habit(session: Session, owner: str, habit_id: str) -> Habit:
    habit = session.scalar(select(Habit).where(Habit.id == habit_id, Habit.owner == owner))
    if habit is None:
        raise HTTPException(404, "Habit not found")
    return habit


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/habits", response_model=list[HabitOutput])
def habits(session: DB, owner: Owner):
    return session.scalars(select(Habit).where(Habit.owner == owner).order_by(Habit.started_at)).all()


@app.post("/habits", response_model=HabitOutput, status_code=201)
def create_habit(body: HabitInput, session: DB, owner: Owner):
    if body.started_at > now():
        raise HTTPException(422, "Start date cannot be in the future")
    category = body.category.strip().lower()
    if category in {
        "alcohol", "smoking", "vaping", "gambling", "sugar", "caffeine",
        "social media", "gaming", "fast food", "pornography", "compulsive shopping",
    }:
        # Serialize the check and insertion across simultaneous SQLite writers.
        session.execute(text("BEGIN IMMEDIATE"))
        existing = session.scalar(
            select(Habit.id)
            .where(Habit.owner == owner, func.lower(func.trim(Habit.category)) == category)
            .limit(1)
        )
        if existing is not None:
            raise HTTPException(409, "This category is already being tracked")
    habit = Habit(id=str(uuid4()), owner=owner, **body.model_dump())
    session.add(habit)
    session.commit()
    return habit


@app.post("/habits/{habit_id}/reset", response_model=HabitOutput)
def reset_habit(habit_id: str, body: ResetInput, session: DB, owner: Owner):
    habit = find_habit(session, owner, habit_id)
    if not habit.started_at < body.ended_at <= now():
        raise HTTPException(422, "Reset date must be after the start and no later than now")
    previous_start = habit.started_at
    result = session.execute(
        update(Habit)
        .where(Habit.id == habit_id, Habit.owner == owner, Habit.started_at == previous_start)
        .values(started_at=body.ended_at)
    )
    if result.rowcount != 1:
        raise HTTPException(409, "Habit changed. Reload before attempting another reset.")
    session.add(
        Reset(id=str(uuid4()), habit_id=habit_id, started_at=previous_start, ended_at=body.ended_at)
    )
    session.commit()
    return habit


@app.delete("/habits/{habit_id}", status_code=204)
def delete_habit(habit_id: str, session: DB, owner: Owner):
    session.delete(find_habit(session, owner, habit_id))
    session.commit()
