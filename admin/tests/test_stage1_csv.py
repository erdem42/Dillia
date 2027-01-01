from __future__ import annotations

import shutil
import tempfile
import unittest
from pathlib import Path

from fastapi.testclient import TestClient

from admin.app import app
from admin.config import SES_DIR, WORDS_CSV_PATH
from admin.csv_engine import read_words_csv
from admin.state import save_admin_state
from admin.validator import evaluate_dataset


class Stage1CsvAndValidationTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = Path(tempfile.mkdtemp(prefix="dillia_admin_s1_"))
        self.csv_path = self.tmp_dir / "words.csv"
        self.backups_dir = self.tmp_dir / "backups"
        self.ses_dir = self.tmp_dir / "ses"
        self.gorsel_dir = self.tmp_dir / "gorsel"
        self.state_path = self.tmp_dir / "admin_state.json"

        self.ses_dir.mkdir()
        self.gorsel_dir.mkdir()

        # Başlangıç verisi olarak gerçek words.csv'den ilk 3 kelimeyi ve seslerini kopyala
        real_rows = read_words_csv(WORDS_CSV_PATH)[:3]
        self.assertEqual(len(real_rows), 3)

        header = (
            "id,en,tr,pos,gorsel_tip,gorsel,kategori,seviye,"
            "ornek_en,ornek_tr,ornek_form,alt_siralar,ses_kelime,ses_ornek\n"
        )
        lines = [header]
        for r in real_rows:
            lines.append(
                ",".join(
                    [
                        r["id"],
                        r["en"],
                        r["tr"],
                        r["pos"],
                        r["gorsel_tip"],
                        r["gorsel"],
                        r["kategori"],
                        r["seviye"],
                        r["ornek_en"],
                        r["ornek_tr"],
                        r["ornek_form"],
                        r["alt_siralar"],
                        r["ses_kelime"],
                        r["ses_ornek"],
                    ]
                )
                + "\n"
            )
            if r["ses_kelime"]:
                (self.ses_dir / r["ses_kelime"]).write_bytes(b"FAKE_MP3")
            if r["ses_ornek"]:
                (self.ses_dir / r["ses_ornek"]).write_bytes(b"FAKE_MP3_EX")

        self.csv_path.write_text("".join(lines), encoding="utf-8")

        app.state.words_csv_path = self.csv_path
        app.state.ses_dir = self.ses_dir
        app.state.gorsel_dir = self.gorsel_dir
        app.state.backups_dir = self.backups_dir
        app.state.state_path = self.state_path
        self.client = TestClient(app)

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp_dir, ignore_errors=True)

    def test_real_100_words_csv_passes_validation(self) -> None:
        """Gerçek content_src/words.csv dosyasındaki ilk 100 başlangıç kelimesinin tamamı hatasız ve yayına hazır olmalı."""
        all_rows = read_words_csv(WORDS_CSV_PATH)
        self.assertGreaterEqual(len(all_rows), 100)
        rows = all_rows[:100]
        report = evaluate_dataset(rows, ses_dir=SES_DIR)
        self.assertEqual(report["counts"]["total"], 100)
        self.assertEqual(report["counts"]["publish_ready"], 100)
        self.assertEqual(report["counts"]["with_errors"], 0)
        # Soyut kelimeler (w0076..w0083 -> 8 adet görselsiz kelime) tespit edilmeli
        self.assertEqual(report["counts"]["missing_visual"], 8)

    def test_preview_and_apply_rules_end_to_end(self) -> None:
        """
        1) okunus sütunu yok sayılır
        2) Aynı en + farklı pos uyarı verir ama yeni olarak kabul edilir
        3) Aynı en + aynı pos 'tekrar' sayılır ve atlanır
        4) Örnek cümlede hedef kelime yoksa 'hatali' sayılır
        5) Sesi olmayan yeni kelime kaydedilir ama 'publish_ready=False' olur
        6) Kayıttan önce yedek alınır, silme yapılmaz, Türkçe karakterler UTF-8 korunur
        """
        upload_csv = (
            "id,en,tr,pos,okunus,gorsel_tip,gorsel,kategori,seviye,ornek_en,ornek_tr,ornek_form,alt_siralar,ses_kelime,ses_ornek\n"
            ",water,sulamak,fiil,votır,emoji,🚿,fiil,A2,Please water the plants.,Lütfen çiçekleri sula.,,,water_v.mp3,water_v_ex.mp3\n"
            "w0002,tea,demli çay,isim,ti,emoji,🍵,içecek,A1,She likes hot tea.,Sıcak çayı sever.,,,tea.mp3,tea_ex.mp3\n"
            ",coffee,kahve kopyası,isim,,emoji,☕,içecek,A1,I drink coffee.,Kahve içerim.,,,coffee.mp3,coffee_ex.mp3\n"
            ", smile ,gülümsemek,fiil,,,,duygu,A1,He laughed loudly.,Yüksek sesle güldü.,,,smile.mp3,smile_ex.mp3\n"
        )

        res = self.client.post(
            "/api/csv/preview",
            files={"file": ("yukleme.csv", upload_csv.encode("utf-8"), "text/csv")},
        )
        self.assertEqual(res.status_code, 200)
        data = res.json()

        # okunus notu
        self.assertTrue(any("okunus" in n for n in data["notes"]))
        self.assertEqual(data["summary"]["yeni"], 1)       # water (fiil) -> otomatik w0004
        self.assertEqual(data["summary"]["degisecek"], 1)  # w0002 tea -> demli çay
        self.assertEqual(data["summary"]["tekrar"], 1)     # coffee (isim)
        self.assertEqual(data["summary"]["hatali"], 1)     # smile cümlede geçmiyor
        self.assertEqual(data["summary"]["korunan_mevcut"], 2)  # w0001 ve w0003 korunuyor

        # water (fiil) için farklı tür uyarısı ve eksik ses uyarısı var mı?
        yeni_item = data["yeni"][0]
        self.assertEqual(yeni_item["id"], "w0004")
        self.assertTrue(any("farklı türde" in w for w in yeni_item["warnings"]))
        self.assertTrue(any("Ses eksik" in w for w in yeni_item["warnings"]))

        # Hatalı/tekrar satır varken onay kutusu işaretlenmeden kaydetmeye izin vermemeli
        bad_apply = self.client.post(
            "/api/csv/apply",
            json={"preview_token": data["preview_token"], "allow_skip_invalid": False},
        )
        self.assertEqual(bad_apply.status_code, 400)

        # Onay kutusuyla kaydet
        ok_apply = self.client.post(
            "/api/csv/apply",
            json={"preview_token": data["preview_token"], "allow_skip_invalid": True},
        )
        self.assertEqual(ok_apply.status_code, 200)
        apply_data = ok_apply.json()
        self.assertEqual(apply_data["saved_new"], 1)
        self.assertEqual(apply_data["saved_updated"], 1)
        self.assertEqual(apply_data["total_words"], 4)  # 3 mevcut + 1 yeni (silme yok!)
        self.assertIsNotNone(apply_data["backup_file"])
        self.assertTrue((self.backups_dir / apply_data["backup_file"]).exists())

        # Türkçe karakterler UTF-8 olarak bozulmadan yazıldı mı?
        saved_rows = read_words_csv(self.csv_path)
        tea_row = next(r for r in saved_rows if r["id"] == "w0002")
        self.assertEqual(tea_row["tr"], "demli çay")

        # Sesi olmayan yeni kelime listede var ama yayına hazır değil
        summary = self.client.get("/api/validation-summary").json()
        self.assertEqual(summary["counts"]["total"], 4)
        self.assertEqual(summary["counts"]["publish_ready"], 3)
        self.assertEqual(summary["counts"]["missing_audio"], 1)

    def test_published_id_cannot_be_reassigned_and_cp1254_semicolon_works(self) -> None:
        """
        1) Yayınlanmış ID başka bir İngilizce kelimeye verilemez.
        2) Windows Türkçe Excel CP1254 + noktalı virgül (;) CSV sorunsuz okunur.
        """
        save_admin_state(
            {
                "current_version": 1,
                "published_words": {"w0001": {"en": "coffee", "first_version": 1}},
                "releases": [],
            },
            state_path=self.state_path,
        )

        excel_tr_csv = (
            "id;en;tr;pos;kategori;seviye\r\n"
            "w0001;espresso;sert kahve;isim;içecek;A1\r\n"
            ";ışık;ışık ve çağdaş;isim;doğa;A2\r\n"
        )
        cp1254_bytes = excel_tr_csv.encode("cp1254")

        res = self.client.post(
            "/api/csv/preview",
            files={"file": ("excel_tr.csv", cp1254_bytes, "text/csv")},
        )
        self.assertEqual(res.status_code, 200)
        data = res.json()

        # CP1254 ve noktalı virgül algılandı mı?
        self.assertTrue(any("CP1254" in n for n in data["notes"]))
        self.assertTrue(any("Noktalı virgül" in n for n in data["notes"]))

        # w0001 kilitli olduğu için 'hatali' listesine düşmeli
        self.assertEqual(data["summary"]["hatali"], 1)
        self.assertTrue(any("Yayınlanmış ID kilitlidir" in e for e in data["hatali"][0]["errors"]))

        # Türkçe karakterli yeni satır bozulmadan okunmuş olmalı
        self.assertEqual(data["summary"]["yeni"], 1)
        self.assertEqual(data["yeni"][0]["tr"], "ışık ve çağdaş")


if __name__ == "__main__":
    unittest.main()
