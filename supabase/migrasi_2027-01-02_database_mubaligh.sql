-- ==============================================================================
-- Migrasi 2 Jan 2027: DATABASE MT-MS (Mubaligh Tugasan & Mubaligh Setempat)
-- Jalankan sekali di Supabase SQL Editor. Aman dijalankan ulang.
-- Hak akses sama dengan Database Generus:
--   admin & pengurus   : lihat + tambah/ubah/hapus semua data
--   guru / pengajar    : lihat data kelompoknya sendiri
--   viewer             : lihat semua data
-- Laki-laki disebut Mubaligh, perempuan Mubalighot (ditentukan dari kolom gender).
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.mubaligh (
    id BIGSERIAL PRIMARY KEY,
    tipe VARCHAR(2) NOT NULL CHECK (tipe IN ('MT', 'MS')),
    gender VARCHAR(1) NOT NULL CHECK (gender IN ('L', 'P')),
    nama VARCHAR(150) NOT NULL,
    tempat_lahir VARCHAR(100),
    tanggal_lahir DATE,
    jenjang VARCHAR(30) CHECK (jenjang IN ('Belum Nikah', 'Berumah Tangga')),
    kelompok VARCHAR(50) NOT NULL,
    desa VARCHAR(100),
    no_hp VARCHAR(30),
    nama_ortu VARCHAR(150),
    alamat TEXT,
    status VARCHAR(30) DEFAULT 'Aktif' CHECK (status IN ('Aktif', 'Nonaktif')),
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_mubaligh_tipe ON public.mubaligh(tipe);
CREATE INDEX IF NOT EXISTS idx_mubaligh_kelompok ON public.mubaligh(kelompok);

ALTER TABLE public.mubaligh ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Authenticated read mubaligh" ON public.mubaligh;
CREATE POLICY "Authenticated read mubaligh" ON public.mubaligh FOR SELECT TO authenticated
USING (public.is_approved() AND (NOT public.is_kelompok_user() OR kelompok = public.my_kelompok()));

DROP POLICY IF EXISTS "Managers write mubaligh" ON public.mubaligh;
CREATE POLICY "Managers write mubaligh" ON public.mubaligh FOR ALL TO authenticated
USING (public.can_manage_ppg()) WITH CHECK (public.can_manage_ppg());

DROP TRIGGER IF EXISTS set_updated_at ON public.mubaligh;
CREATE TRIGGER set_updated_at BEFORE UPDATE ON public.mubaligh FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Realtime: perubahan data langsung tampil di semua perangkat.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
        CREATE PUBLICATION supabase_realtime;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables
                   WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'mubaligh') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.mubaligh;
    END IF;
END $$;
