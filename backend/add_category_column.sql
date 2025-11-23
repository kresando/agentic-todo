-- Tambahkan kolom category ke tabel tasks
ALTER TABLE public.tasks 
ADD COLUMN category TEXT DEFAULT 'personal' CHECK (category IN ('work', 'personal', 'health', 'shopping', 'learning', 'other'));

-- Buat index untuk performa query filter
CREATE INDEX tasks_category_idx ON public.tasks (category);

-- Update existing tasks yang belum punya kategori
UPDATE public.tasks 
SET category = 'personal' 
WHERE category IS NULL;

