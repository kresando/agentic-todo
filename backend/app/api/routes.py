from fastapi import APIRouter, Depends, HTTPException
from typing import List
from app.models.schemas import Task, TaskCreate, AgentInput, AgentResponse
from app.services.supabase import get_supabase
from app.ai.graph import agent_graph
from langchain_core.messages import HumanMessage, AIMessage

router = APIRouter()

# --- Task Management Endpoints ---

@router.get("/tasks", response_model=List[Task])
async def get_tasks(user_id: str): 
    """
    Get all tasks for a specific user.
    Requires user_id as a query parameter.
    """
    if not user_id:
        raise HTTPException(status_code=400, detail="user_id is required")

    supabase = get_supabase()
    # Execute query
    response = supabase.table("tasks").select("*").eq("user_id", user_id).execute()
    
    # Return list (empty list if no data)
    return response.data

@router.post("/tasks", response_model=Task)
async def create_task(task: TaskCreate, user_id: str):
    """
    Create a new task.
    Requires user_id as a query parameter.
    """
    if not user_id:
        raise HTTPException(status_code=400, detail="user_id is required")

    supabase = get_supabase()
    task_data = task.model_dump()
    task_data["user_id"] = user_id
    
    response = supabase.table("tasks").insert(task_data).execute()
    
    if not response.data:
        raise HTTPException(status_code=400, detail="Failed to create task")
        
    return response.data[0]

@router.patch("/tasks/{task_id}", response_model=Task)
async def update_task(task_id: str, updates: dict, user_id: str):
    """
    Update an existing task.
    Requires user_id as a query parameter for security.
    """
    if not user_id:
        raise HTTPException(status_code=400, detail="user_id is required")

    supabase = get_supabase()
    
    # Verify task belongs to user
    check_response = supabase.table("tasks").select("id").eq("id", task_id).eq("user_id", user_id).execute()
    if not check_response.data:
        raise HTTPException(status_code=404, detail="Task not found or unauthorized")
    
    # Update task
    response = supabase.table("tasks").update(updates).eq("id", task_id).execute()
    
    if not response.data:
        raise HTTPException(status_code=400, detail="Failed to update task")
        
    return response.data[0]

@router.delete("/tasks/{task_id}")
async def delete_task(task_id: str, user_id: str):
    """
    Delete a task.
    Requires user_id as a query parameter for security.
    """
    if not user_id:
        raise HTTPException(status_code=400, detail="user_id is required")

    supabase = get_supabase()
    
    # Verify task belongs to user
    check_response = supabase.table("tasks").select("id").eq("id", task_id).eq("user_id", user_id).execute()
    if not check_response.data:
        raise HTTPException(status_code=404, detail="Task not found or unauthorized")
    
    # Delete task
    response = supabase.table("tasks").delete().eq("id", task_id).execute()
    
    return {"message": "Task deleted successfully", "task_id": task_id}

@router.post("/agent/chat", response_model=AgentResponse)
async def chat_agent(input_data: AgentInput):
    """
    Mengirim pesan ke AI Agent (LangGraph) untuk diproses.
    Memanfaatkan history chat dari Supabase sebagai konteks (Memory).
    AI dapat melakukan CRUD operations pada tasks.
    """
    if not input_data.user_id:
        raise HTTPException(status_code=400, detail="user_id is required")

    supabase = get_supabase()
    
    # 1. Fetch Existing Tasks (untuk AI context)
    try:
        tasks_response = supabase.table("tasks")\
            .select("*")\
            .eq("user_id", input_data.user_id)\
            .execute()
        existing_tasks = tasks_response.data if tasks_response.data else []
    except Exception as e:
        print(f"Warning: Failed to fetch tasks: {e}")
        existing_tasks = []
    
    # 2. Fetch Chat History (Ambil 10 pesan terakhir untuk konteks)
    try:
        history_response = supabase.table("chat_messages")\
            .select("role, content")\
            .eq("user_id", input_data.user_id)\
            .order("created_at", desc=True)\
            .limit(10)\
            .execute()
            
        history_data = history_response.data if history_response.data else []
    except Exception as e:
        print(f"Warning: Failed to fetch chat history: {e}")
        history_data = []

    messages_context = []
    
    # 3. Format History ke LangChain Messages
    for msg in reversed(history_data):
        content = msg.get('content')
        role = msg.get('role')
        
        if not content or role == 'system': 
            continue
            
        if role == 'user':
            messages_context.append(HumanMessage(content=content))
        elif role == 'ai':
            messages_context.append(AIMessage(content=content))

    # 4. Tambahkan Query User Saat Ini
    messages_context.append(HumanMessage(content=input_data.query))

    # Konversi input ke format LangGraph State
    initial_state = {
        "messages": messages_context,
        "user_id": input_data.user_id,
        "extracted_tasks": [],
        "task_actions": [],
        "existing_tasks": existing_tasks,  # Kirim existing tasks ke AI
        "next_step": "start"
    }
    
    # Jalankan Graph
    result = await agent_graph.ainvoke(initial_state)
    
    # Ambil pesan terakhir dari AI
    ai_messages = [m for m in result["messages"] if m.type == "ai"]
    last_response = ai_messages[-1].content if ai_messages else "Processing completed."
    
    # Ambil extracted_tasks dan actions dari state
    suggested_tasks = result.get("extracted_tasks", [])
    task_actions = result.get("task_actions", [])
    
    # Execute task actions (update, delete, complete)
    action_results = []
    for action in task_actions:
        action_type = action.get("type")
        task_id = action.get("task_id")
        
        try:
            if action_type == "update":
                changes = action.get("changes", {})
                update_response = supabase.table("tasks").update(changes).eq("id", task_id).eq("user_id", input_data.user_id).execute()
                action_results.append({"type": "update", "task_id": task_id, "success": True})
                
            elif action_type == "delete":
                delete_response = supabase.table("tasks").delete().eq("id", task_id).eq("user_id", input_data.user_id).execute()
                action_results.append({"type": "delete", "task_id": task_id, "success": True})
                
            elif action_type == "complete":
                complete_response = supabase.table("tasks").update({"is_completed": True}).eq("id", task_id).eq("user_id", input_data.user_id).execute()
                action_results.append({"type": "complete", "task_id": task_id, "success": True})
                
            elif action_type == "uncomplete":
                uncomplete_response = supabase.table("tasks").update({"is_completed": False}).eq("id", task_id).eq("user_id", input_data.user_id).execute()
                action_results.append({"type": "uncomplete", "task_id": task_id, "success": True})
                
        except Exception as e:
            print(f"Error executing action {action_type} on task {task_id}: {e}")
            action_results.append({"type": action_type, "task_id": task_id, "success": False, "error": str(e)})
    
    return AgentResponse(
        answer=str(last_response),
        suggested_tasks=suggested_tasks,  # New tasks to create
        task_actions=action_results  # Actions that were executed
    )
