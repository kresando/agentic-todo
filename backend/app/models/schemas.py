from pydantic import BaseModel, Field, ConfigDict
from typing import Optional, List
from datetime import datetime
from uuid import UUID

# --- Shared Properties ---
class TaskBase(BaseModel):
    title: str = Field(..., min_length=1, max_length=255)
    description: Optional[str] = None
    is_completed: bool = False
    due_date: Optional[datetime] = None
    priority: str = "medium"
    tags: List[str] = []
    category: str = "other"
    
    model_config = ConfigDict(from_attributes=True)

# --- Creation ---
class TaskCreate(TaskBase):
    pass

# --- Update ---
class TaskUpdate(BaseModel):
    title: Optional[str] = None
    description: Optional[str] = None
    is_completed: Optional[bool] = None
    due_date: Optional[datetime] = None
    priority: Optional[str] = None
    tags: Optional[List[str]] = None

# --- Response ---
class Task(TaskBase):
    id: UUID
    user_id: UUID
    created_at: datetime
    updated_at: datetime

# --- AI Agent Schemas ---

class AgentInput(BaseModel):
    query: str
    user_id: str  # Biasanya diambil dari Auth Token, tapi untuk internal logic bisa explicit

class AgentStep(BaseModel):
    thought: str
    action: str
    result: str

class AgentResponse(BaseModel):
    answer: str
    suggested_tasks: List[TaskCreate] = []
    task_actions: List[dict] = []  # Actions yang sudah dieksekusi (update, delete, complete)

