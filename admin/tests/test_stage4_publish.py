from __future__ import annotations

import io
import json
import shutil
import sqlite3
import tempfile
import unittest
import zipfile
from pathlib import Path

from fastapi.testclient import TestClient

from admin.app import app
from admin.csv_engine import write_words_csv


class FakeR2Storage:
    """
    Gerçek R2 S3 davranışını ve yükleme sırasını bellekte simüle eder.
    İstenirse belirli bir dosyada ağ kesintisi / hata fırlatabilir.
    """

    def __init__(self) -> None:
        self.objects: dict[str, bytes] = {}
        self.put_history: list[str] = []
        self.fail_on_key_substring: str | None = None

    def head_object_size(self, key: str) -> int | None:
        data = self.objects.get(key)
        return len(data) if data is not None else None

    def put_bytes(self, key: str, data: bytes, content_type: str) -> None:
        if self.fail_on_key_substring and self.fail_on_key_substring in key:
            raise ValueError(f"Simüle edilen ağ kesintisi: {key}")
        self.objects[key] = bytes(data)
        self.put_history.append(key)

    def get_bytes(self, key: str) -> bytes | None:
        return self.objects.get(key)


class Stage4PublishAndRollbackTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = Path(tempfile.mkdtemp(prefix="dillia_admin_s4_"))
        self.csv_path = self.tmp_dir / "words.csv"
        self.backups_dir = self.tmp_dir / "backups"
        self.ses_dir = self.tmp_dir / "ses"
        self.gorsel_dir = self.tmp_dir / "gorsel"
        self.state_path = self.tmp_dir / "admin_state.json"
        self.builds_dir = self.tmp_dir / "releases"
        self.env_path = self.tmp_dir / ".env"

        self.ses_dir.mkdir()
        self.gorsel_dir.mkdir()
        self.builds_dir.mkdir()

        # .env yapılandırılmış olarak hazırla (sahte test değerleri)
        self.env_path.write_text(
            "R2_ACCOUNT_ID=test_acc\n"
            "R2_ACCESS_KEY_ID=test_key\n"
            "R2_SECRET_ACCESS_KEY=test_sec\n"
            "R2_BUCKET_NAME=dillia-test\n",
            encoding="utf-8",
        )

        # 3 kelime:
        # w0001: aktif ve sesi tam -> YAYINLANMALI
        # w0002: aktif ama sesi eksik -> LİSTEDE KALMALI, YAYINLANMAMALI
        # w0003: pasif (aktif=0), sesi tam -> LİSTEDE KALMALI, YAYINLANMAMALI
        rows = [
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
                "ses_kelime": "coffee.mp3",
                "ses_ornek": "coffee_ex.mp3",
                "aktif": "1",
            },
            {
                "id": "w0002",
                "en": "tea",
                "tr": "çay",
                "pos": "isim",
                "gorsel_tip": "emoji",
                "gorsel": "🍵",
                "kategori": "içecek",
                "seviye": "A1",
                "ornek_en": "Hot tea.",
                "ornek_tr": "Sıcak çay.",
                "ornek_form": "",
                "alt_siralar": "",
                "ses_kelime": "tea.mp3",
                "ses_ornek": "tea_ex.mp3",
                "aktif": "1",
            },
            {
                "id": "w0003",
                "en": "water",
                "tr": "su",
                "pos": "isim",
                "gorsel_tip": "emoji",
                "gorsel": "💧",
                "kategori": "içecek",
                "seviye": "A1",
                "ornek_en": "",
                "ornek_tr": "",
                "ornek_form": "",
                "alt_siralar": "",
                "ses_kelime": "water.mp3",
                "ses_ornek": "",
                "aktif": "0",
            },
        ]
        write_words_csv(rows, csv_path=self.csv_path, backups_dir=self.backups_dir)

        # Sadece w0001 ve pasif w0003 seslerini oluştur; w0002'nin sesleri eksik!
        (self.ses_dir / "coffee.mp3").write_bytes(b"COFFEE_AUDIO_BYTES")
        (self.ses_dir / "coffee_ex.mp3").write_bytes(b"COFFEE_EX_AUDIO_BYTES")
        (self.ses_dir / "water.mp3").write_bytes(b"WATER_AUDIO_BYTES")

        self.fake_r2 = FakeR2Storage()

        app.state.words_csv_path = self.csv_path
        app.state.ses_dir = self.ses_dir
        app.state.gorsel_dir = self.gorsel_dir
        app.state.backups_dir = self.backups_dir
        app.state.state_path = self.state_path
        app.state.env_path = self.env_path
        app.state.releases_build_dir = self.builds_dir
        app.state.r2_storage = self.fake_r2
        self.client = TestClient(app)

    def tearDown(self) -> None:
        app.state.r2_storage = None
        shutil.rmtree(self.tmp_dir, ignore_errors=True)

    def test_full_publish_skip_unchanged_midway_crash_and_rollback(self) -> None:
        # 1) Plan kontrolü: 1 yayına hazır, 1 eksik ses, 1 pasif
        plan = self.client.get("/api/publish/plan").json()
        self.assertEqual(plan["next_version"], 1)
        self.assertEqual(plan["counts"]["publish_ready"], 1)
        self.assertEqual(plan["counts"]["excluded_missing_audio"], 1)
        self.assertEqual(plan["counts"]["excluded_passive"], 1)

        # Yerel dry-run sürüm numarasını artırmadan çalışmalı
        dry = self.client.post("/api/publish/dry-run")
        self.assertEqual(dry.status_code, 200)
        self.assertEqual(dry.json()["word_count"], 1)

        # Onaysız yayın isteği reddedilmeli
        unconfirmed = self.client.post("/api/publish/execute", json={"confirmed": False})
        self.assertEqual(unconfirmed.status_code, 400)

        # 2) SÜRÜM v1 YAYINI
        pub1 = self.client.post(
            "/api/publish/execute",
            json={"confirmed": True, "note": "Ilk yayin"},
        )
        self.assertEqual(pub1.status_code, 200)
        p1_data = pub1.json()
        self.assertEqual(p1_data["version"], 1)
        self.assertEqual(p1_data["word_count"], 1)
        self.assertEqual(len(p1_data["uploaded_packages"]), 1)
        self.assertEqual(len(p1_data["skipped_packages"]), 0)

        # Yükleme sırası kontrolü: ÖNCE .zip paketi, SONRA content_v1.db, EN SON manifest.json!
        self.assertTrue(self.fake_r2.put_history[0].endswith(".zip"))
        self.assertEqual(self.fake_r2.put_history[1], "content_v1.db")
        self.assertEqual(self.fake_r2.put_history[2], "manifests/manifest_v1.json")
        self.assertEqual(self.fake_r2.put_history[3], "manifest.json")

        # R2'deki SQLite veritabanında sadece w0001 olmalı (sessiz w0002 ve pasif w0003 girmemeli!)
        check_db = self.tmp_dir / "downloaded_v1.db"
        check_db.write_bytes(self.fake_r2.objects["content_v1.db"])
        conn = sqlite3.connect(str(check_db))
        try:
            ids_in_db = [r[0] for r in conn.execute("SELECT id FROM words;").fetchall()]
            self.assertEqual(ids_in_db, ["w0001"])
        finally:
            conn.close()

        # R2'deki .zip gerçekten geçerli bir ZIP arşivi olmalı
        pkg_v1_name = p1_data["uploaded_packages"][0]
        with zipfile.ZipFile(io.BytesIO(self.fake_r2.objects[pkg_v1_name]), "r") as zf:
            self.assertEqual(sorted(zf.namelist()), ["ses/coffee.mp3", "ses/coffee_ex.mp3"])

        # Yayınlanan w0001'in İngilizce kelimesi artık kilitlenmiş olmalı!
        lock_try = self.client.put(
            "/api/words/w0001",
            json={
                "id": "w0001",
                "en": "espresso",
                "tr": "kahve",
                "pos": "isim",
                "gorsel_tip": "emoji",
                "gorsel": "☕",
                "kategori": "içecek",
                "seviye": "A1",
                "ses_kelime": "coffee.mp3",
            },
        )
        self.assertEqual(lock_try.status_code, 400)

        # 3) SÜRÜM v2: Sadece Türkçe anlamı güncelle (medya dosyaları değişmedi!)
        # Değişmeyen .zip paketi R2'ye TEKRAR YÜKLENMEMELİ!
        self.client.put(
            "/api/words/w0001",
            json={
                "id": "w0001",
                "en": "coffee",
                "tr": "türk kahvesi",
                "pos": "isim",
                "gorsel_tip": "emoji",
                "gorsel": "☕",
                "kategori": "içecek",
                "seviye": "A1",
                "ornek_en": "I drink coffee.",
                "ornek_tr": "Kahve içerim.",
                "ses_kelime": "coffee.mp3",
                "ses_ornek": "coffee_ex.mp3",
            },
        )
        self.fake_r2.put_history.clear()
        pub2 = self.client.post("/api/publish/execute", json={"confirmed": True})
        self.assertEqual(pub2.status_code, 200)
        p2_data = pub2.json()
        self.assertEqual(p2_data["version"], 2)
        self.assertEqual(p2_data["uploaded_packages"], [])
        self.assertEqual(p2_data["skipped_packages"], [pkg_v1_name])
        # put_history içinde hiçbir .zip yüklemesi olmamalı!
        self.assertFalse(any(k.endswith(".zip") for k in self.fake_r2.put_history))

        # 4) YARIDA KESİLME TESTİ: w0002'nin seslerini tamamla, content_v3.db yüklenirken hata verdir!
        # Canlıdaki manifest.json v2 olarak kalmalı, uygulama bozulmamalı!
        (self.ses_dir / "tea.mp3").write_bytes(b"TEA_AUDIO")
        (self.ses_dir / "tea_ex.mp3").write_bytes(b"TEA_EX_AUDIO")
        self.fake_r2.fail_on_key_substring = "content_v3.db"

        crash_res = self.client.post("/api/publish/execute", json={"confirmed": True})
        self.assertEqual(crash_res.status_code, 400)
        live_manifest_after_crash = json.loads(self.fake_r2.objects["manifest.json"].decode("utf-8"))
        self.assertEqual(live_manifest_after_crash["version"], 2)

        # Hatayı kaldır ve v3'ü (2 kelime: coffee + tea) başarıyla yayınla
        self.fake_r2.fail_on_key_substring = None
        pub3 = self.client.post("/api/publish/execute", json={"confirmed": True})
        self.assertEqual(pub3.status_code, 200)
        self.assertEqual(pub3.json()["version"], 3)
        self.assertEqual(pub3.json()["word_count"], 2)

        # 5) ÖNCEKİ SÜRÜME DÖNME (ROLLBACK): v3'ten v1'e geri dön!
        self.fake_r2.put_history.clear()
        rb = self.client.post(
            "/api/publish/rollback",
            json={"confirmed": True, "target_version": 1},
        )
        self.assertEqual(rb.status_code, 200)
        rb_data = rb.json()
        self.assertEqual(rb_data["new_version"], 4)
        self.assertEqual(rb_data["restored_from_version"], 1)
        self.assertEqual(rb_data["word_count"], 1)
        self.assertEqual(rb_data["re_uploaded_files"], [])

        # Canlıdaki manifest.json v4 numaralı olmalı ve content_v1.db'ye işaret etmeli
        live_manifest_rb = json.loads(self.fake_r2.objects["manifest.json"].decode("utf-8"))
        self.assertEqual(live_manifest_rb["version"], 4)
        self.assertEqual(live_manifest_rb["contentDb"]["name"], "content_v1.db")

        # Geri dönülmüş olsa bile v3'te bir kez yayınlanmış olan w0002 (tea) ID'si hâlâ kilitli kalmalı!
        w0002_reassign = self.client.put(
            "/api/words/w0002",
            json={
                "id": "w0002",
                "en": "milk",
                "tr": "süt",
                "pos": "isim",
                "kategori": "içecek",
                "seviye": "A1",
                "ses_kelime": "tea.mp3",
            },
        )
        self.assertEqual(w0002_reassign.status_code, 400)

    def test_publish_stops_when_admin_state_missing_or_behind_r2_manifest(self) -> None:
        # Senaryo 1: R2'de zaten v5 manifest.json var ama yerel admin_state.json YOK!
        self.fake_r2.objects["manifest.json"] = json.dumps(
            {
                "version": 5,
                "wordCount": 1,
                "contentDb": {"name": "content_v5.db", "size": 10, "sha256": "a" * 64},
                "packages": [],
            }
        ).encode("utf-8")
        self.assertFalse(self.state_path.exists())

        plan_missing = self.client.get("/api/publish/plan").json()
        self.assertFalse(plan_missing["can_publish_data"])
        self.assertTrue(
            any("admin_state.json bulunamadı" in r for r in plan_missing["block_reasons"])
        )

        self.fake_r2.put_history.clear()
        res_missing = self.client.post(
            "/api/publish/execute",
            json={"confirmed": True, "note": "State yokken deneme"},
        )
        self.assertEqual(res_missing.status_code, 400)
        self.assertIn("admin_state.json bulunamadı", res_missing.json()["detail"])
        # R2'ye tek bir bayt bile yüklenmemiş olmalı!
        self.assertEqual(self.fake_r2.put_history, [])

        # Senaryo 2: Yerel admin_state.json var ama R2'nin gerisinde (v3 < v5)!
        self.state_path.write_text(
            json.dumps(
                {
                    "current_version": 3,
                    "published_words": {"w0001": {"en": "coffee", "first_version": 1}},
                    "releases": [],
                }
            ),
            encoding="utf-8",
        )
        plan_behind = self.client.get("/api/publish/plan").json()
        self.assertFalse(plan_behind["can_publish_data"])
        self.assertTrue(any("gerisinde" in r for r in plan_behind["block_reasons"]))

        res_behind = self.client.post(
            "/api/publish/execute",
            json={"confirmed": True, "note": "Gerideyken deneme"},
        )
        self.assertEqual(res_behind.status_code, 400)
        self.assertIn("gerisinde", res_behind.json()["detail"])
        self.assertEqual(self.fake_r2.put_history, [])

        # Rollback de gerideki admin_state ile durdurulmalı
        rb_behind = self.client.post(
            "/api/publish/rollback",
            json={"confirmed": True, "target_version": 1},
        )
        self.assertEqual(rb_behind.status_code, 400)
        self.assertIn("gerisinde", rb_behind.json()["detail"])

        # Senaryo 3: Yerel admin_state senkronize edildiğinde (v5 == R2 v5),
        # yeni sürüm R2'deki sürümden kesin büyük (v6 > v5) olarak yayınlanır.
        self.state_path.write_text(
            json.dumps(
                {
                    "current_version": 5,
                    "published_words": {"w0001": {"en": "coffee", "first_version": 1}},
                    "releases": [],
                }
            ),
            encoding="utf-8",
        )
        res_ok = self.client.post(
            "/api/publish/execute",
            json={"confirmed": True, "note": "Senkron yayin"},
        )
        self.assertEqual(res_ok.status_code, 200)
        self.assertEqual(res_ok.json()["version"], 6)
        live_manifest = json.loads(self.fake_r2.objects["manifest.json"].decode("utf-8"))
        self.assertGreater(live_manifest["version"], 5)
        self.assertEqual(live_manifest["version"], 6)


if __name__ == "__main__":
    unittest.main()
