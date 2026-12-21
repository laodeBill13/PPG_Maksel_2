-- Migrasi 2026-12-21: Realtime update + akses Guru / Pengajar ke Dokumentasi & Arsip Kurikulum.
-- Jalankan sekali di Supabase Dashboard → SQL Editor. Aman dijalankan ulang.

-- ============================================================================
-- 1. REALTIME: perubahan data langsung terkirim ke semua browser yang sedang membuka aplikasi.
--    Realtime tetap mengikuti RLS: tiap pengguna hanya menerima perubahan data yang boleh ia lihat.
-- ============================================================================
DO $$
DECLARE t TEXT;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
        CREATE PUBLICATION supabase_realtime;
    END IF;
    FOREACH t IN ARRAY ARRAY['generus', 'absensi', 'program_kerja', 'laporan_lupg', 'dokumentasi',
                             'arsip_dokumen', 'struktur_pengurus', 'profiles', 'pengaturan_sistem'] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_publication_tables
                       WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = t) THEN
            EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', t);
        END IF;
    END LOOP;
END $$;

-- ============================================================================
-- 2. DOKUMENTASI: Guru / Pengajar melihat, menambah, mengubah & menghapus dokumentasi KELOMPOKNYA SENDIRI.
--    Admin & pengurus tetap mengelola semua dokumentasi.
-- ============================================================================
DROP POLICY IF EXISTS "Authenticated read dokumentasi" ON public.dokumentasi;
CREATE POLICY "Authenticated read dokumentasi" ON public.dokumentasi FOR SELECT TO authenticated
USING (public.can_manage_ppg() OR (public.is_kelompok_user() AND kelompok = public.my_kelompok()));

DROP POLICY IF EXISTS "Kelompok write own dokumentasi" ON public.dokumentasi;
CREATE POLICY "Kelompok write own dokumentasi" ON public.dokumentasi FOR ALL TO authenticated
USING (public.is_kelompok_user() AND kelompok = public.my_kelompok())
WITH CHECK (public.is_kelompok_user() AND kelompok = public.my_kelompok());

-- ============================================================================
-- 3. ARSIP: Guru / Pengajar hanya MELIHAT & MENGUNDUH berkas kategori Kurikulum.
--    Upload, ubah & hapus arsip tetap khusus admin & pengurus.
-- ============================================================================
DROP POLICY IF EXISTS "Authenticated read arsip" ON public.arsip_dokumen;
CREATE POLICY "Authenticated read arsip" ON public.arsip_dokumen FOR SELECT TO authenticated
USING (public.can_manage_ppg() OR (public.is_kelompok_user() AND kategori = 'Kurikulum'));

-- ============================================================================
-- 4. FILE (Storage) untuk Guru / Pengajar
--    - foto dokumentasi: unggah, lihat & hapus foto milik kelompoknya (atau yang ia unggah sendiri)
--    - arsip: hanya file yang tercatat sebagai arsip Kurikulum (file RAB & arsip lain tetap tertutup)
-- ============================================================================
DROP POLICY IF EXISTS "Kelompok read PPG files" ON storage.objects;
CREATE POLICY "Kelompok read PPG files" ON storage.objects FOR SELECT TO authenticated
USING (public.is_kelompok_user() AND (
    (bucket_id = 'ppg-dokumentasi' AND (
        owner_id = auth.uid()::text
        OR EXISTS (SELECT 1 FROM public.dokumentasi d WHERE d.storage_path = storage.objects.name AND d.kelompok = public.my_kelompok())))
    OR (bucket_id = 'ppg-arsip' AND
        EXISTS (SELECT 1 FROM public.arsip_dokumen a WHERE a.storage_path = storage.objects.name AND a.kategori = 'Kurikulum'))
));

DROP POLICY IF EXISTS "Kelompok upload dokumentasi" ON storage.objects;
CREATE POLICY "Kelompok upload dokumentasi" ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id = 'ppg-dokumentasi' AND public.is_kelompok_user());

DROP POLICY IF EXISTS "Kelompok delete own dokumentasi" ON storage.objects;
CREATE POLICY "Kelompok delete own dokumentasi" ON storage.objects FOR DELETE TO authenticated
USING (bucket_id = 'ppg-dokumentasi' AND public.is_kelompok_user() AND (
    owner_id = auth.uid()::text
    OR EXISTS (SELECT 1 FROM public.dokumentasi d WHERE d.storage_path = storage.objects.name AND d.kelompok = public.my_kelompok())));
