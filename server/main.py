import json
import os
import sqlite3
from contextlib import asynccontextmanager, closing
from pathlib import Path
from typing import Annotated, Literal, Self

from fastapi import FastAPI, Header, HTTPException
from pydantic import BaseModel, ConfigDict, Field, model_validator


DB_PATH = Path(os.environ.get("MEMO_DB") or Path(__file__).with_name("memo.sqlite3"))
UUID_PATTERN = r"^[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$"
SyncCode = Annotated[str, Header(alias="X-Sync-Code", pattern=UUID_PATTERN)]
# 与客户端的 Number.isSafeInteger 校验保持一致。
MAX_SAFE_INTEGER = 2**53 - 1


class Memo(BaseModel):
    model_config = ConfigDict(strict=True, extra="forbid")

    id: Annotated[str, Field(pattern=UUID_PATTERN)]
    title: str
    content: str
    tags: Annotated[list[Literal["daily", "study", "urgent"]], Field(min_length=1, max_length=3)]
    isCompleted: bool
    updatedAt: Annotated[int, Field(ge=-MAX_SAFE_INTEGER, le=MAX_SAFE_INTEGER)]

    @model_validator(mode="after")
    def check_memo(self) -> Self:
        # 只用去空白后的文本判断是否为空，保存时保留原文。
        if not (self.title + self.content).replace("\ufeff", "").strip():
            raise ValueError("标题与正文至少填写一项")
        if len(self.tags) != len(set(self.tags)):
            raise ValueError("标签不能重复")
        return self


@asynccontextmanager
async def lifespan(_app: FastAPI):
    with closing(sqlite3.connect(DB_PATH)) as db, db:
        db.execute("CREATE TABLE IF NOT EXISTS memo_data (sync_code TEXT PRIMARY KEY, data TEXT)")
    yield


app = FastAPI(lifespan=lifespan, docs_url=None, redoc_url=None, openapi_url=None)


@app.get("/health")
def health() -> dict[str, bool]:
    with closing(sqlite3.connect(DB_PATH)) as db:
        db.execute("SELECT 1 FROM memo_data LIMIT 1").fetchone()
    return {"ok": True}


@app.get("/memos")
def get_memos(sync_code: SyncCode) -> list[dict]:
    with closing(sqlite3.connect(DB_PATH)) as db:
        row = db.execute(
            "SELECT data FROM memo_data WHERE sync_code = ?",
            (sync_code.lower(),),
        ).fetchone()

    if row is None:
        raise HTTPException(status_code=404, detail="同步码不存在")
    return json.loads(row[0])


@app.put("/memos")
def put_memos(
    sync_code: SyncCode,
    memos: list[Memo],
    _content_type: Annotated[
        str, Header(alias="Content-Type", pattern=r"(?i)^application/json(?:\s*;.*)?$")
    ],
) -> dict[str, bool]:
    if len({memo.id.lower() for memo in memos}) != len(memos):
        raise HTTPException(status_code=422, detail="备忘录 ID 重复")
    data = json.dumps([memo.model_dump() for memo in memos], ensure_ascii=False)
    # 请求校验通过后，用一条 SQL 原子覆盖整份数据。
    with closing(sqlite3.connect(DB_PATH)) as db, db:
        db.execute(
            """
            INSERT INTO memo_data (sync_code, data) VALUES (?, ?)
            ON CONFLICT(sync_code) DO UPDATE SET data = excluded.data
            """,
            (sync_code.lower(), data),
        )
    return {"ok": True}
