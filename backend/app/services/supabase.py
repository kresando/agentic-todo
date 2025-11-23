from supabase import create_client, Client
from app.core.config import settings

class SupabaseService:
    _instance = None
    client: Client = None

    def __new__(cls):
        if cls._instance is None:
            cls._instance = super(SupabaseService, cls).__new__(cls)
            try:
                cls.client = create_client(
                    settings.SUPABASE_URL, 
                    settings.SUPABASE_KEY
                )
            except Exception as e:
                print(f"Failed to initialize Supabase client: {e}")
                # Dalam production, sebaiknya raise error atau handle graceful degradation
        return cls._instance

    @classmethod
    def get_client(cls) -> Client:
        if cls._instance is None:
            cls()
        return cls.client

supabase_service = SupabaseService()

def get_supabase() -> Client:
    return supabase_service.get_client()

