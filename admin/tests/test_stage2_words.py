from __future__ import annotations

import shutil
import tempfile
import unittest
from pathlib import Path

from fastapi.testclient import TestClient

from admin.app import app
from admin.config import WORDS_CSV_PATH
from admin.csv_engine import read_words_csv, write_words_csv
from admin.state import save_admin_state


class Stage2WordsListAndEditTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = Path(tempfile.mkdtemp(prefix="dillia_admin_s2_"))
        self.csv_path = self.tmp_dir / "words.csv"
        self.backups_dir = self.tmp_dir / "backups"
        self.ses_dir = self.tmp_dir / "ses"
        self.gorsel_dir = self.tmp_dir / "gorsel"
        self.state_path = self.tmp_dir / "admin_state.json"

        self.ses_dir.mkdir()
        self.gorsel_dir.mkdir()

        # Gerçek words.csv'den 4 çeşitli kelime seç:
        # w0001 coffee (A1, içecek, emoji)
        # w0002 tea (A1, içecek, emoji)
        # w0078 hope (A2, soyut, görselsiz)
        # w0098 sister (A1, aile, İzmir'de içeren Türkçe örnek)
        all_real = {r["id"]: r for r in read_words_csv(WORDS_CSV_PATH)}
        sample_rows = [
            all_real["w0001"],
            all_real["w0002"],
            all_real["w0078"],
            all_real["w0098"],
        ]
        write_words_csv(sample_rows, csv_path=self.csv_path, backups_dir=self.backups_dir)

        for r in sample_rows:
            if r["ses_kelime"]:
                (self.ses_dir / r["ses_kelime"]).write_bytes(b"MP3_DATA")
            if r["ses_ornek"]:
                (self.ses_dir / r["ses_ornek"]).write_bytes(b"MP3_EX_DATA")

        app.state.words_csv_path = self.csv_path
        app.state.ses_dir = self.ses_dir
        app.state.gorsel_dir = self.gorsel_dir
        app.state.backups_dir = self.backups_dir
        app.state.state_path = self.state_path
        self.client = TestClient(app)

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp_dir, ignore_errors=True)

    def test_search_and_filters_work_accurately(self) -> None:
        # 1) Tüm liste
        res = self.client.get("/api/words").json()
        self.assertEqual(res["total_filtered"], 4)
        self.assertEqual(res["available_levels"], ["A1", "A2"])

        # 2) Türkçe İ/i duyarlı arama ("izmir" -> "İzmir'de")
        res_tr = self.client.get("/api/words", params={"q": "izmir"}).json()
        self.assertEqual(res_tr["total_filtered"], 1)
        self.assertEqual(res_tr["items"][0]["row"]["id"], "w0098")

        # 3) Seviye filtresi (A2 -> w0078 hope)
        res_lvl = self.client.get("/api/words", params={"seviye": "A2"}).json()
        self.assertEqual(res_lvl["total_filtered"], 1)
        self.assertEqual(res_lvl["items"][0]["row"]["en"], "hope")

        # 4) Kategori filtresi (içecek -> 2 kelime)
        res_cat = self.client.get("/api/words", params={"kategori": "içecek"}).json()
        self.assertEqual(res_cat["total_filtered"], 2)

        # 5) Eksik görsel filtresi (soyut kelime w0078 hope)
        res_vis = self.client.get("/api/words", params={"durum": "eksik_gorsel"}).json()
        self.assertEqual(res_vis["total_filtered"], 1)
        self.assertEqual(res_vis["items"][0]["row"]["id"], "w0078")

    def test_create_edit_passive_and_locks(self) -> None:
        # 1) Aynı en + pos ile yeni ekleme engellenir
        dup_res = self.client.post(
            "/api/words",
            json={
                "en": "coffee",
                "tr": "kahve 2",
                "pos": "isim",
                "kategori": "içecek",
                "seviye": "A1",
            },
        )
        self.assertEqual(dup_res.status_code, 400)

        # 2) Aynı en, farklı pos (hope -> fiil) uyarı verir ama kaydedilir (ses yok -> eksik_ses)
        ok_create = self.client.post(
            "/api/words",
            json={
                "en": "hope",
                "tr": "ummak",
                "pos": "fiil",
                "kategori": "fiil",
                "seviye": "A2",
            },
        )
        self.assertEqual(ok_create.status_code, 200)
        created = ok_create.json()
        new_id = created["item"]["row"]["id"]
        self.assertEqual(new_id, "w0099")
        self.assertFalse(created["item"]["publish_ready"])
        self.assertTrue(any("farklı türde" in w for w in created["item"]["warnings"]))
        self.assertIsNotNone(created["backup_file"])

        # Eksik ses filtresinde yeni eklenen sessiz kelime görünmeli
        missing_audio_res = self.client.get("/api/words", params={"durum": "eksik_ses"}).json()
        self.assertEqual(missing_audio_res["total_filtered"], 1)
        self.assertEqual(missing_audio_res["items"][0]["row"]["id"], "w0099")

        # 3) Yayınlanmış ID kilidi: w0001 yayınlandıktan sonra en değiştirilemez ama tr değiştirilebilir
        save_admin_state(
            {
                "current_version": 1,
                "published_words": {"w0001": {"en": "coffee", "first_version": 1}},
                "releases": [],
            },
            state_path=self.state_path,
        )

        locked_fail = self.client.put(
            "/api/words/w0001",
            json={
                "id": "w0001",
                "en": "latte",
                "tr": "sütlü kahve",
                "pos": "isim",
                "gorsel_tip": "emoji",
                "gorsel": "☕",
                "kategori": "içecek",
                "seviye": "A1",
                "ses_kelime": "coffee.mp3",
            },
        )
        self.assertEqual(locked_fail.status_code, 400)
        self.assertIn("kilitlidir", locked_fail.json()["detail"])

        # Aynı İngilizce kelimeyle Türkçe anlamını güncellemek serbest
        locked_ok = self.client.put(
            "/api/words/w0001",
            json={
                "id": "w0001",
                "en": "coffee",
                "tr": "filtre kahve",
                "pos": "isim",
                "gorsel_tip": "emoji",
                "gorsel": "☕",
                "kategori": "içecek",
                "seviye": "A1",
                "ornek_en": "I drink coffee every morning.",
                "ornek_tr": "Her sabah kahve içerim.",
                "ses_kelime": "coffee.mp3",
                "ses_ornek": "coffee_ex.mp3",
            },
        )
        self.assertEqual(locked_ok.status_code, 200)
        self.assertEqual(locked_ok.json()["item"]["row"]["tr"], "filtre kahve")

        # 4) Pasife alma (silme yok): kelime listede kalır, yayına hazır olmaktan çıkar
        pasif_res = self.client.patch("/api/words/w0002/active", json={"is_active": False})
        self.assertEqual(pasif_res.status_code, 200)
        self.assertFalse(pasif_res.json()["item"]["is_active"])
        self.assertFalse(pasif_res.json()["item"]["publish_ready"])

        pasif_list = self.client.get("/api/words", params={"durum": "pasif"}).json()
        self.assertEqual(pasif_list["total_filtered"], 1)
        self.assertEqual(pasif_list["items"][0]["row"]["id"], "w0002")

        # 5) Ses önizleme ucu güvenli çalışmalı
        audio_ok = self.client.get("/api/media/ses/coffee.mp3")
        self.assertEqual(audio_ok.status_code, 200)
        self.assertEqual(audio_ok.content, b"MP3_DATA")


if __name__ == "__main__":
    unittest.main()
