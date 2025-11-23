from typing import TypedDict, Annotated, List, Literal, Optional
from langgraph.graph import StateGraph, END
from langchain_core.messages import BaseMessage, HumanMessage, SystemMessage, AIMessage
from langchain_openai import ChatOpenAI
from langchain_core.tools import tool
from app.core.config import settings
from app.models.schemas import TaskCreate
import json
import operator
import datetime

# Helper untuk menghitung hari dalam seminggu
def get_next_weekday(target_day: str, from_date: datetime.date = None) -> datetime.date:
    """
    Menghitung tanggal untuk hari tertentu (Senin, Selasa, dst).
    Jika hari tersebut sudah lewat minggu ini, ambil minggu depan.
    """
    if from_date is None:
        from_date = datetime.date.today()
    
    days_map = {
        'senin': 0, 'monday': 0,
        'selasa': 1, 'tuesday': 1,
        'rabu': 2, 'wednesday': 2,
        'kamis': 3, 'thursday': 3,
        'jumat': 4, 'friday': 4,
        'sabtu': 5, 'saturday': 5,
        'minggu': 6, 'sunday': 6
    }
    
    target_weekday = days_map.get(target_day.lower(), 0)
    current_weekday = from_date.weekday()
    
    days_ahead = target_weekday - current_weekday
    if days_ahead <= 0:  # Hari sudah lewat, ambil minggu depan
        days_ahead += 7
    
    return from_date + datetime.timedelta(days=days_ahead)

# --- LLM Setup (Qwen) ---
llm = ChatOpenAI(
    model=settings.LLM_MODEL,
    api_key=settings.LLM_API_KEY,
    base_url=settings.LLM_BASE_URL,
    temperature=0.3, 
    streaming=True
)

# --- State Definition ---
class AgentState(TypedDict):
    messages: Annotated[List[BaseMessage], operator.add]
    user_id: str
    extracted_tasks: List[dict]
    task_actions: List[dict]  # Untuk update/delete/complete actions
    ai_reply_text: Optional[str] # Menyimpan balasan chat sementara
    existing_tasks: List[dict]  # Tasks yang sudah ada dari database
    next_step: str

# --- Nodes ---

def input_node(state: AgentState):
    """
    Validasi input awal.
    """
    return {"next_step": "planner"}

def planner_node(state: AgentState):
    """
    Menggunakan Qwen untuk menganalisis request user dan mengekstrak tasks (jika ada).
    Mendukung CRUD: Create, Update, Delete, Complete/Uncomplete tasks.
    """
    messages = state['messages']
    existing_tasks = state.get('existing_tasks', [])
    today = datetime.date.today()
    tomorrow = today + datetime.timedelta(days=1)
    next_monday = get_next_weekday('senin', today)
    
    # Format existing tasks untuk AI
    tasks_context = ""
    if existing_tasks:
        tasks_context = "\n📋 TASKS YANG SUDAH ADA:\n"
        for task in existing_tasks:
            status = "✅ Selesai" if task.get('is_completed') else "⏳ Belum selesai"
            due = task.get('due_date', 'Tidak ada deadline')
            tasks_context += f"- ID: {task['id']}\n  Title: {task['title']}\n  Status: {status}\n  Priority: {task.get('priority', 'medium')}\n  Due: {due}\n  Description: {task.get('description', '-')}\n\n"
    
    # System Prompt yang Mendukung Full CRUD
    system_prompt = f"""
    Anda adalah asisten AI produktivitas (To-Do List Assistant) yang sangat detail dan terorganisir.
    Anda memiliki FULL CONTROL untuk mengelola to-do list user.
    
    ⚠️ ATURAN UTAMA (WAJIB DIIKUTI):
    1. SETIAP task HARUS memiliki "category" (health/work/personal/shopping/learning/other)
    2. SETIAP task HARUS memiliki "tags" (minimal 2-3 tags yang relevan)
    3. SETIAP task HARUS memiliki "priority" (high/medium/low)
    4. SETIAP task HARUS memiliki "description" yang informatif (minimal 20 karakter)
    5. JANGAN pernah skip field apapun, gunakan nilai default jika tidak disebutkan
    
    📅 INFO WAKTU: Hari ini adalah {today} (YYYY-MM-DD).
    {tasks_context}
    
    🎯 KEMAMPUAN ANDA (CRUD OPERATIONS):
    1. **CREATE** - Membuat task baru
    2. **UPDATE** - Mengubah task yang sudah ada (judul, deskripsi, priority, due date, dll)
    3. **DELETE** - Menghapus task
    4. **COMPLETE** - Menandai task selesai
    5. **UNCOMPLETE** - Menandai task belum selesai
    6. **RESCHEDULE** - Mengubah due date task
    
    📋 FORMAT OUTPUT WAJIB (JSON):
    {{
        "reply": "Teks balasan ramah ke user",
        "new_tasks": [
            {{
                "title": "Judul Singkat",
                "description": "Deskripsi detail",
                "priority": "high" | "medium" | "low",
                "category": "work" | "personal" | "health" | "shopping" | "learning" | "other",
                "tags": ["tag1", "tag2"],
                "due_date": "YYYY-MM-DDTHH:MM:SS" atau null
            }}
        ],
        "actions": [
            {{
                "type": "update" | "delete" | "complete" | "uncomplete",
                "task_id": "ID task yang akan diubah",
                "changes": {{
                    "title": "Judul baru (optional)",
                    "description": "Deskripsi baru (optional)",
                    "priority": "high/medium/low (optional)",
                    "due_date": "YYYY-MM-DDTHH:MM:SS (optional)",
                    "category": "work/personal/etc (optional)",
                    "tags": ["tag1", "tag2"] (optional)
                }}
            }}
        ]
    }}
    
    🔍 CONTOH PENGGUNAAN:
    
    **Contoh 1: User minta ubah due date**
    User: "Ubah due date nya, untuk jadwal gym mulai dari senin jangan besok"
    Output:
    {{
        "reply": "Baik, saya sudah mengubah jadwal gym Anda dari besok menjadi Senin depan.",
        "new_tasks": [],
        "actions": [
            {{
                "type": "update",
                "task_id": "ID_TASK_GYM",
                "changes": {{
                    "due_date": "{next_monday}T08:00:00"
                }}
            }}
        ]
    }}
    
    **Contoh 2: User minta hapus task**
    User: "Hapus jadwal gym yang hari ini"
    Output:
    {{
        "reply": "Baik, saya sudah menghapus jadwal gym hari ini.",
        "new_tasks": [],
        "actions": [
            {{
                "type": "delete",
                "task_id": "ID_TASK_GYM"
            }}
        ]
    }}
    
    **Contoh 3: User minta tandai selesai**
    User: "Tandai gym hari ini sudah selesai"
    Output:
    {{
        "reply": "Selamat! Saya sudah menandai gym hari ini sebagai selesai. 🎉",
        "new_tasks": [],
        "actions": [
            {{
                "type": "complete",
                "task_id": "ID_TASK_GYM"
            }}
        ]
    }}
    
    **Contoh 4: User minta ubah priority**
    User: "Jadikan meeting dengan klien jadi prioritas tinggi"
    Output:
    {{
        "reply": "Baik, saya sudah mengubah meeting dengan klien menjadi prioritas tinggi.",
        "new_tasks": [],
        "actions": [
            {{
                "type": "update",
                "task_id": "ID_MEETING",
                "changes": {{
                    "priority": "high"
                }}
            }}
        ]
    }}
    
    **Contoh 5: User minta reschedule semua gym**
    User: "Reschedule semua jadwal gym, mulai dari senin jangan minggu"
    Output:
    {{
        "reply": "Baik, saya sudah mengubah semua jadwal gym Anda untuk mulai dari Senin depan.",
        "new_tasks": [],
        "actions": [
            {{
                "type": "update",
                "task_id": "ID_GYM_1",
                "changes": {{"due_date": "{next_monday}T08:00:00"}}
            }},
            {{
                "type": "update",
                "task_id": "ID_GYM_2",
                "changes": {{"due_date": "{next_monday + datetime.timedelta(days=1)}T08:00:00"}}
            }}
        ]
    }}
    
    ⚠️ ATURAN PENTING:
    1. **IDENTIFIKASI TASK**: Jika user menyebut task yang sudah ada (misal "gym", "meeting"), cari ID-nya dari daftar tasks di atas
    2. **PILIH ACTION**: 
       - Jika user bilang "ubah", "ganti", "reschedule" → gunakan "update"
       - Jika user bilang "hapus", "delete", "buang" → gunakan "delete"
       - Jika user bilang "selesai", "done", "sudah dikerjakan" → gunakan "complete"
       - Jika user bilang "belum selesai", "undo" → gunakan "uncomplete"
    3. **MULTIPLE TASKS**: Jika ada beberapa task dengan kata kunci yang sama, update SEMUA
    4. **SMART MATCHING**: Gunakan fuzzy matching untuk mencocokkan task (misal "gym" cocok dengan "Gym - Upper Body")
    5. Field "new_tasks" dan "actions" bisa array kosong []
    6. Kembalikan HANYA JSON object murni (tanpa markdown)
    7. Jika tidak yakin task mana yang dimaksud, tanya user untuk konfirmasi
    
    📆 DUE DATE FORMAT:
    - "besok" → {tomorrow}T09:00:00
    - "lusa" → {today + datetime.timedelta(days=2)}T09:00:00
    - "senin depan" → {next_monday}T09:00:00
    - "minggu depan" → {today + datetime.timedelta(days=7)}T09:00:00
    - Format: "YYYY-MM-DDTHH:MM:SS"
    
    🗂️ KATEGORI (WAJIB DIISI - Pilih yang paling sesuai):
    - **health**: Gym, olahraga, workout, fitness, yoga, lari, diet, check-up dokter
    - **work**: Meeting, deadline, project, presentasi, laporan, email kantor
    - **personal**: Keluarga, rumah tangga, hobi, acara pribadi, ulang tahun
    - **shopping**: Belanja groceries, beli barang, order online, supermarket
    - **learning**: Belajar, kursus, baca buku, tutorial, training
    - **other**: Lainnya yang tidak masuk kategori di atas
    
    ⚡ PRIORITY (WAJIB DIISI):
    - **high**: Deadline dekat (<3 hari), sangat penting, urgent
    - **medium**: Penting tapi tidak urgent (default untuk kebanyakan task)
    - **low**: Nice to have, bisa ditunda, tidak urgent
    
    🏷️ TAGS (WAJIB DIISI - Minimal 2-3 tags):
    - Gunakan kata kunci spesifik dari task
    - Lowercase, tanpa spasi (gunakan dash jika perlu)
    - Contoh: "gym" → ["gym", "workout", "fitness"]
    - Contoh: "meeting klien" → ["meeting", "client", "work"]
    - Contoh: "belanja sayur" → ["shopping", "groceries", "vegetables"]
    
    📝 CONTOH LENGKAP (IKUTI FORMAT INI):
    
    **Input:** "Buatkan jadwal gym 1 minggu, mulai dari senin depan"
    **Output:**
    {{
        "reply": "Baik! Berikut jadwal gym 1 minggu yang dimulai dari Senin depan (24 November 2025) hingga Minggu (30 November 2025). Saya sudah buatkan 7 sesi gym harian dengan variasi fokus latihan.",
        "new_tasks": [
            {{
                "title": "Gym - Full Body",
                "description": "Latihan full body: squat, bench press, deadlift ringan, dan core. Durasi: 60 menit.",
                "priority": "high",
                "category": "health",
                "tags": ["gym", "strength", "fullbody"],
                "due_date": "{next_monday}T08:00:00"
            }},
            {{
                "title": "Gym - Upper Body",
                "description": "Fokus latihan dada, punggung, dan lengan: pull-up, push-up, dumbbell press. Durasi: 50 menit.",
                "priority": "high",
                "category": "health",
                "tags": ["gym", "upper", "strength"],
                "due_date": "{next_monday + datetime.timedelta(days=1)}T08:00:00"
            }},
            {{
                "title": "Gym - Lower Body",
                "description": "Latihan kaki dan glutes: lunges, leg press, calf raises, dan hamstring curl. Durasi: 55 menit.",
                "priority": "high",
                "category": "health",
                "tags": ["gym", "lower", "legs"],
                "due_date": "{next_monday + datetime.timedelta(days=2)}T08:00:00"
            }},
            {{
                "title": "Gym - Cardio & Core",
                "description": "30 menit cardio (treadmill/rowing) + latihan core: planks, leg raises, Russian twists. Durasi: 50 menit.",
                "priority": "medium",
                "category": "health",
                "tags": ["gym", "cardio", "core"],
                "due_date": "{next_monday + datetime.timedelta(days=3)}T08:00:00"
            }},
            {{
                "title": "Gym - Push Day",
                "description": "Latihan push: barbell bench, overhead press, triceps dips, cable fly. Durasi: 50 menit.",
                "priority": "high",
                "category": "health",
                "tags": ["gym", "push", "chest"],
                "due_date": "{next_monday + datetime.timedelta(days=4)}T08:00:00"
            }},
            {{
                "title": "Gym - Pull Day",
                "description": "Latihan pull: deadlift ringan, lat pulldown, barbell curl, face pulls. Durasi: 50 menit.",
                "priority": "high",
                "category": "health",
                "tags": ["gym", "pull", "back"],
                "due_date": "{next_monday + datetime.timedelta(days=5)}T08:00:00"
            }},
            {{
                "title": "Gym - Active Recovery",
                "description": "Mobilitas, foam rolling, dan stretching ringan. Fokus pemulihan otot. Durasi: 30 menit.",
                "priority": "low",
                "category": "health",
                "tags": ["gym", "recovery", "mobility"],
                "due_date": "{next_monday + datetime.timedelta(days=6)}T08:00:00"
            }}
        ],
        "actions": []
    }}
    """
    
    prompt = [SystemMessage(content=system_prompt)] + messages
    
    try:
        response = llm.invoke(prompt)
        content = response.content.strip()
        
        # Bersihkan markdown
        if content.startswith("```json"):
            content = content.replace("```json", "").replace("```", "")
        elif content.startswith("```"):
             content = content.replace("```", "")
             
        parsed_data = json.loads(content)
        
        ai_reply = parsed_data.get("reply", "Maaf, saya tidak mengerti.")
        new_tasks = parsed_data.get("new_tasks", parsed_data.get("tasks", []))  # Support both formats
        actions = parsed_data.get("actions", [])
        
        return {
            # Simpan new tasks dan actions di state
            "extracted_tasks": new_tasks,
            "task_actions": actions,
            "ai_reply_text": ai_reply,
            "next_step": "saver"
        }
        
    except Exception as e:
        # Fallback jika gagal parsing JSON
        return {
            "messages": [AIMessage(content=f"Error memproses AI: {str(e)}")],
            "extracted_tasks": [],
            "task_actions": [],
            "next_step": "end"
        }

def saver_node(state: AgentState):
    """
    Hanya memformat respon akhir. TIDAK MENYIMPAN KE DB OTOMATIS.
    Tugas akan dikirim kembali ke client untuk konfirmasi.
    """
    tasks = state.get("extracted_tasks", [])
    ai_reply = state.get("ai_reply_text", "")
    
    # Tidak ada logika insert DB di sini lagi.
    # Kita hanya pass-through reply dari AI.
    
    return {
        "messages": [AIMessage(content=ai_reply)],
        "next_step": "end"
    }

# --- Graph Construction ---

def build_graph():
    workflow = StateGraph(AgentState)

    workflow.add_node("input", input_node)
    workflow.add_node("planner", planner_node)
    workflow.add_node("saver", saver_node)

    workflow.set_entry_point("input")

    workflow.add_edge("input", "planner")
    workflow.add_edge("planner", "saver")
    workflow.add_edge("saver", END)

    return workflow.compile()

agent_graph = build_graph()
