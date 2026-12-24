from __future__ import annotations

import shutil
import tempfile
import unittest
from pathlib import Path

from fastapi.testclient import TestClient

from admin.app import app
from admin.csv_engine import read_words_csv, write_words_csv


class Stage3MediaMatchingTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = Path(tempfile.mkdtemp(prefix="dillia_admin_s3_"))
        self.csv_path = self.tmp_dir / "words.csv"
        self.backups_dir = self.tmp_dir / "backups"
        self.ses_dir = self.tmp_dir / "ses"
        self.gorsel_dir = self.tmp_dir / "gorsel"
        self.state_path = self.tmp_dir / "admin_state.json"
        self.staging_root = self.tmp_dir / "staging"

        self.ses_dir.mkdir()
        self.gorsel_dir.mkdir()
        self.staging_root.mkdir()

        # 3 test kelimesi:
        # w0001 coffee (isim) - sesleri henüz yok
        # w0090 book (isim)   - sesleri var
        # w0101 book (fiil)   - aynı İngilizce kelime farklı pos! Sesleri yok
        sample_rows = [
            {
                "id": "w0001",
                "en": "coffee",
                "tr": "kahve",
                "pos": "isim",
                "gorsel_tip": "emoji",
                "gorsel": "☕",
                "kategori": "içecek",
                "seviye": "A1",
                "ornek_en": "I drink coffee.",
                "ornek_tr": "Kahve içerim.",
                "ornek_form": "",
                "alt_siralar": "",
                "ses_kelime": "",
                "ses_ornek": "",
                "aktif": "1",
            },
            {
                "id": "w0090",
                "en": "book",
                "tr": "kitap",
                "pos": "isim",
                "gorsel_tip": "emoji",
                "gorsel": "📚",
                "kategori": "okul",
                "seviye": "A1",
                "ornek_en": "Read a book.",
                "ornek_tr": "Kitap oku.",
                "ornek_form": "",
                "alt_siralar": "",
                "ses_kelime": "book.mp3",
                "ses_ornek": "book_ex.mp3",
                "aktif": "1",
            },
            {
                "id": "w0101",
                "en": "book",
                "tr": "yer ayırtmak",
                "pos": "fiil",
                "gorsel_tip": "",
                "gorsel": "",
                "kategori": "fiil",
                "seviye": "A2",
                "ornek_en": "We booked a room.",
                "ornek_tr": "Oda ayırttık.",
                "ornek_form": "booked",
                "alt_siralar": "",
                "ses_kelime": "",
                "ses_ornek": "",
                "aktif": "1",
            },
        ]
        write_words_csv(sample_rows, csv_path=self.csv_path, backups_dir=self.backups_dir)
        (self.ses_dir / "book.mp3").write_bytes(b"OLD_BOOK_AUDIO")
        (self.ses_dir / "book_ex.mp3").write_bytes(b"OLD_BOOK_EX")

        app.state.words_csv_path = self.csv_path
        app.state.ses_dir = self.ses_dir
        app.state.gorsel_dir = self.gorsel_dir
        app.state.backups_dir = self.backups_dir
        app.state.state_path = self.state_path
        app.state.media_staging_root = self.staging_root
        self.client = TestClient(app)

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp_dir, ignore_errors=True)

    def test_bulk_media_preview_homograph_choice_unmatched_and_apply(self) -> None:
        # Başlangıçta 2 kelimenin sesi eksik (w0001 ve w0101)
        ov1 = self.client.get("/api/media/overview").json()
        self.assertEqual(len(ov1["missing_media_words"]), 2)

        files = [
            ("files", ("coffee.mp3", b"COFFEE_MP3", "audio/mpeg")),
            ("files", ("coffee_ex.mp3", b"COFFEE_EX_MP3", "audio/mpeg")),
            ("files", ("coffee.webp", b"RIFF_WEBP_IMG", "image/webp")),
            ("files", ("book.mp3", b"SHARED_BOOK_MP3", "audio/mpeg")),
            ("files", ("book_fiil_ex.mp3", b"BOOK_VERB_EX_MP3", "audio/mpeg")),
            ("files", ("uzay_gemisi.mp3", b"UNMATCHED_MP3", "audio/mpeg")),
            ("files", ("notlar.txt", b"HELLO", "text/plain")),
        ]
        res = self.client.post("/api/media/preview", files=files)
        self.assertEqual(res.status_code, 200)
        preview = res.json()

        # 4 tekil eşleşen: coffee.mp3, coffee_ex.mp3, coffee.webp, book_fiil_ex.mp3
        self.assertEqual(preview["summary"]["eslesen"], 4)
        # 1 tür seçimi bekleyen: book.mp3 (w0090 isim ve w0101 fiil)
        self.assertEqual(preview["summary"]["secim_bekleyen"], 1)
        # 2 eşleşmeyen: uzay_gemisi.mp3 ve notlar.txt
        self.assertEqual(preview["summary"]["eslesmeyen"], 2)

        amb = preview["secim_bekleyen"][0]
        self.assertEqual(amb["filename"], "book.mp3")
        cand_ids = {c["id"] for c in amb["candidates"]}
        self.assertEqual(cand_ids, {"w0090", "w0101"})

        unmatched_names = {u["filename"] for u in preview["eslesmeyen"]}
        self.assertEqual(unmatched_names, {"uzay_gemisi.mp3", "notlar.txt"})

        # Tekil eşleşenlerin tamamını + book.mp3'ü w0101 (fiil) kelimesine ata
        assignments = [
            {"file_id": item["file_id"], "word_ids": [item["word"]["id"]]}
            for item in preview["eslesen"]
        ]
        assignments.append({"file_id": amb["file_id"], "word_ids": ["w0101"]})

        apply_res = self.client.post(
            "/api/media/apply",
            json={"batch_id": preview["batch_id"], "assignments": assignments},
        )
        self.assertEqual(apply_res.status_code, 200)
        applied = apply_res.json()
        self.assertEqual(applied["saved_audio_files"], 4)
        self.assertEqual(applied["saved_image_files"], 1)
        self.assertIsNotNone(applied["backup_file"])

        # Eşleşmeyen dosyalar ses/ veya gorsel/ klasörüne yazılmamış olmalı
        self.assertFalse((self.ses_dir / "uzay_gemisi.mp3").exists())
        self.assertFalse((self.ses_dir / "notlar.txt").exists())

        # Görsel dosyası gorsel/ klasöründe ve CSV'de gorsel_tip='dosya' olmalı
        self.assertTrue((self.gorsel_dir / "coffee.webp").exists())
        updated_rows = {r["id"]: r for r in read_words_csv(self.csv_path)}
        self.assertEqual(updated_rows["w0001"]["gorsel_tip"], "dosya")
        self.assertEqual(updated_rows["w0001"]["gorsel"], "coffee.webp")
        self.assertEqual(updated_rows["w0101"]["ses_kelime"], "book.mp3")
        self.assertEqual(updated_rows["w0101"]["ses_ornek"], "book_fiil_ex.mp3")

        # Artık eksik sesli hiçbir kelime kalmamalı (3/3 yayına hazır!)
        ov2 = self.client.get("/api/media/overview").json()
        self.assertEqual(len(ov2["missing_media_words"]), 0)
        self.assertEqual(ov2["counts"]["publish_ready"], 3)


if __name__ == "__main__":
    unittest.main()
