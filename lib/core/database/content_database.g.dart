// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'content_database.dart';

// ignore_for_file: type=lint
class $WordsTable extends Words with TableInfo<$WordsTable, ContentWord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enMeta = const VerificationMeta('en');
  @override
  late final GeneratedColumn<String> en = GeneratedColumn<String>(
    'en',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trMeta = const VerificationMeta('tr');
  @override
  late final GeneratedColumn<String> tr = GeneratedColumn<String>(
    'tr',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _posMeta = const VerificationMeta('pos');
  @override
  late final GeneratedColumn<String> pos = GeneratedColumn<String>(
    'pos',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _gorselTipMeta = const VerificationMeta(
    'gorselTip',
  );
  @override
  late final GeneratedColumn<String> gorselTip = GeneratedColumn<String>(
    'gorsel_tip',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _gorselMeta = const VerificationMeta('gorsel');
  @override
  late final GeneratedColumn<String> gorsel = GeneratedColumn<String>(
    'gorsel',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kategoriMeta = const VerificationMeta(
    'kategori',
  );
  @override
  late final GeneratedColumn<String> kategori = GeneratedColumn<String>(
    'kategori',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seviyeMeta = const VerificationMeta('seviye');
  @override
  late final GeneratedColumn<String> seviye = GeneratedColumn<String>(
    'seviye',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ornekEnMeta = const VerificationMeta(
    'ornekEn',
  );
  @override
  late final GeneratedColumn<String> ornekEn = GeneratedColumn<String>(
    'ornek_en',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ornekTrMeta = const VerificationMeta(
    'ornekTr',
  );
  @override
  late final GeneratedColumn<String> ornekTr = GeneratedColumn<String>(
    'ornek_tr',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ornekFormMeta = const VerificationMeta(
    'ornekForm',
  );
  @override
  late final GeneratedColumn<String> ornekForm = GeneratedColumn<String>(
    'ornek_form',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _altSiralarMeta = const VerificationMeta(
    'altSiralar',
  );
  @override
  late final GeneratedColumn<String> altSiralar = GeneratedColumn<String>(
    'alt_siralar',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sesKelimeMeta = const VerificationMeta(
    'sesKelime',
  );
  @override
  late final GeneratedColumn<String> sesKelime = GeneratedColumn<String>(
    'ses_kelime',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sesOrnekMeta = const VerificationMeta(
    'sesOrnek',
  );
  @override
  late final GeneratedColumn<String> sesOrnek = GeneratedColumn<String>(
    'ses_ornek',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    en,
    tr,
    pos,
    gorselTip,
    gorsel,
    kategori,
    seviye,
    ornekEn,
    ornekTr,
    ornekForm,
    altSiralar,
    sesKelime,
    sesOrnek,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'words';
  @override
  VerificationContext validateIntegrity(
    Insertable<ContentWord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('en')) {
      context.handle(_enMeta, en.isAcceptableOrUnknown(data['en']!, _enMeta));
    } else if (isInserting) {
      context.missing(_enMeta);
    }
    if (data.containsKey('tr')) {
      context.handle(_trMeta, tr.isAcceptableOrUnknown(data['tr']!, _trMeta));
    } else if (isInserting) {
      context.missing(_trMeta);
    }
    if (data.containsKey('pos')) {
      context.handle(
        _posMeta,
        pos.isAcceptableOrUnknown(data['pos']!, _posMeta),
      );
    } else if (isInserting) {
      context.missing(_posMeta);
    }
    if (data.containsKey('gorsel_tip')) {
      context.handle(
        _gorselTipMeta,
        gorselTip.isAcceptableOrUnknown(data['gorsel_tip']!, _gorselTipMeta),
      );
    }
    if (data.containsKey('gorsel')) {
      context.handle(
        _gorselMeta,
        gorsel.isAcceptableOrUnknown(data['gorsel']!, _gorselMeta),
      );
    }
    if (data.containsKey('kategori')) {
      context.handle(
        _kategoriMeta,
        kategori.isAcceptableOrUnknown(data['kategori']!, _kategoriMeta),
      );
    } else if (isInserting) {
      context.missing(_kategoriMeta);
    }
    if (data.containsKey('seviye')) {
      context.handle(
        _seviyeMeta,
        seviye.isAcceptableOrUnknown(data['seviye']!, _seviyeMeta),
      );
    } else if (isInserting) {
      context.missing(_seviyeMeta);
    }
    if (data.containsKey('ornek_en')) {
      context.handle(
        _ornekEnMeta,
        ornekEn.isAcceptableOrUnknown(data['ornek_en']!, _ornekEnMeta),
      );
    }
    if (data.containsKey('ornek_tr')) {
      context.handle(
        _ornekTrMeta,
        ornekTr.isAcceptableOrUnknown(data['ornek_tr']!, _ornekTrMeta),
      );
    }
    if (data.containsKey('ornek_form')) {
      context.handle(
        _ornekFormMeta,
        ornekForm.isAcceptableOrUnknown(data['ornek_form']!, _ornekFormMeta),
      );
    }
    if (data.containsKey('alt_siralar')) {
      context.handle(
        _altSiralarMeta,
        altSiralar.isAcceptableOrUnknown(data['alt_siralar']!, _altSiralarMeta),
      );
    }
    if (data.containsKey('ses_kelime')) {
      context.handle(
        _sesKelimeMeta,
        sesKelime.isAcceptableOrUnknown(data['ses_kelime']!, _sesKelimeMeta),
      );
    } else if (isInserting) {
      context.missing(_sesKelimeMeta);
    }
    if (data.containsKey('ses_ornek')) {
      context.handle(
        _sesOrnekMeta,
        sesOrnek.isAcceptableOrUnknown(data['ses_ornek']!, _sesOrnekMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ContentWord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ContentWord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      en: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}en'],
      )!,
      tr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tr'],
      )!,
      pos: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pos'],
      )!,
      gorselTip: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gorsel_tip'],
      ),
      gorsel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gorsel'],
      ),
      kategori: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kategori'],
      )!,
      seviye: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}seviye'],
      )!,
      ornekEn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ornek_en'],
      ),
      ornekTr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ornek_tr'],
      ),
      ornekForm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ornek_form'],
      ),
      altSiralar: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}alt_siralar'],
      ),
      sesKelime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ses_kelime'],
      )!,
      sesOrnek: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ses_ornek'],
      ),
    );
  }

  @override
  $WordsTable createAlias(String alias) {
    return $WordsTable(attachedDatabase, alias);
  }
}

class ContentWord extends DataClass implements Insertable<ContentWord> {
  final String id;
  final String en;
  final String tr;
  final String pos;
  final String? gorselTip;
  final String? gorsel;
  final String kategori;
  final String seviye;
  final String? ornekEn;
  final String? ornekTr;
  final String? ornekForm;
  final String? altSiralar;
  final String sesKelime;
  final String? sesOrnek;
  const ContentWord({
    required this.id,
    required this.en,
    required this.tr,
    required this.pos,
    this.gorselTip,
    this.gorsel,
    required this.kategori,
    required this.seviye,
    this.ornekEn,
    this.ornekTr,
    this.ornekForm,
    this.altSiralar,
    required this.sesKelime,
    this.sesOrnek,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['en'] = Variable<String>(en);
    map['tr'] = Variable<String>(tr);
    map['pos'] = Variable<String>(pos);
    if (!nullToAbsent || gorselTip != null) {
      map['gorsel_tip'] = Variable<String>(gorselTip);
    }
    if (!nullToAbsent || gorsel != null) {
      map['gorsel'] = Variable<String>(gorsel);
    }
    map['kategori'] = Variable<String>(kategori);
    map['seviye'] = Variable<String>(seviye);
    if (!nullToAbsent || ornekEn != null) {
      map['ornek_en'] = Variable<String>(ornekEn);
    }
    if (!nullToAbsent || ornekTr != null) {
      map['ornek_tr'] = Variable<String>(ornekTr);
    }
    if (!nullToAbsent || ornekForm != null) {
      map['ornek_form'] = Variable<String>(ornekForm);
    }
    if (!nullToAbsent || altSiralar != null) {
      map['alt_siralar'] = Variable<String>(altSiralar);
    }
    map['ses_kelime'] = Variable<String>(sesKelime);
    if (!nullToAbsent || sesOrnek != null) {
      map['ses_ornek'] = Variable<String>(sesOrnek);
    }
    return map;
  }

  WordsCompanion toCompanion(bool nullToAbsent) {
    return WordsCompanion(
      id: Value(id),
      en: Value(en),
      tr: Value(tr),
      pos: Value(pos),
      gorselTip: gorselTip == null && nullToAbsent
          ? const Value.absent()
          : Value(gorselTip),
      gorsel: gorsel == null && nullToAbsent
          ? const Value.absent()
          : Value(gorsel),
      kategori: Value(kategori),
      seviye: Value(seviye),
      ornekEn: ornekEn == null && nullToAbsent
          ? const Value.absent()
          : Value(ornekEn),
      ornekTr: ornekTr == null && nullToAbsent
          ? const Value.absent()
          : Value(ornekTr),
      ornekForm: ornekForm == null && nullToAbsent
          ? const Value.absent()
          : Value(ornekForm),
      altSiralar: altSiralar == null && nullToAbsent
          ? const Value.absent()
          : Value(altSiralar),
      sesKelime: Value(sesKelime),
      sesOrnek: sesOrnek == null && nullToAbsent
          ? const Value.absent()
          : Value(sesOrnek),
    );
  }

  factory ContentWord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ContentWord(
      id: serializer.fromJson<String>(json['id']),
      en: serializer.fromJson<String>(json['en']),
      tr: serializer.fromJson<String>(json['tr']),
      pos: serializer.fromJson<String>(json['pos']),
      gorselTip: serializer.fromJson<String?>(json['gorselTip']),
      gorsel: serializer.fromJson<String?>(json['gorsel']),
      kategori: serializer.fromJson<String>(json['kategori']),
      seviye: serializer.fromJson<String>(json['seviye']),
      ornekEn: serializer.fromJson<String?>(json['ornekEn']),
      ornekTr: serializer.fromJson<String?>(json['ornekTr']),
      ornekForm: serializer.fromJson<String?>(json['ornekForm']),
      altSiralar: serializer.fromJson<String?>(json['altSiralar']),
      sesKelime: serializer.fromJson<String>(json['sesKelime']),
      sesOrnek: serializer.fromJson<String?>(json['sesOrnek']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'en': serializer.toJson<String>(en),
      'tr': serializer.toJson<String>(tr),
      'pos': serializer.toJson<String>(pos),
      'gorselTip': serializer.toJson<String?>(gorselTip),
      'gorsel': serializer.toJson<String?>(gorsel),
      'kategori': serializer.toJson<String>(kategori),
      'seviye': serializer.toJson<String>(seviye),
      'ornekEn': serializer.toJson<String?>(ornekEn),
      'ornekTr': serializer.toJson<String?>(ornekTr),
      'ornekForm': serializer.toJson<String?>(ornekForm),
      'altSiralar': serializer.toJson<String?>(altSiralar),
      'sesKelime': serializer.toJson<String>(sesKelime),
      'sesOrnek': serializer.toJson<String?>(sesOrnek),
    };
  }

  ContentWord copyWith({
    String? id,
    String? en,
    String? tr,
    String? pos,
    Value<String?> gorselTip = const Value.absent(),
    Value<String?> gorsel = const Value.absent(),
    String? kategori,
    String? seviye,
    Value<String?> ornekEn = const Value.absent(),
    Value<String?> ornekTr = const Value.absent(),
    Value<String?> ornekForm = const Value.absent(),
    Value<String?> altSiralar = const Value.absent(),
    String? sesKelime,
    Value<String?> sesOrnek = const Value.absent(),
  }) => ContentWord(
    id: id ?? this.id,
    en: en ?? this.en,
    tr: tr ?? this.tr,
    pos: pos ?? this.pos,
    gorselTip: gorselTip.present ? gorselTip.value : this.gorselTip,
    gorsel: gorsel.present ? gorsel.value : this.gorsel,
    kategori: kategori ?? this.kategori,
    seviye: seviye ?? this.seviye,
    ornekEn: ornekEn.present ? ornekEn.value : this.ornekEn,
    ornekTr: ornekTr.present ? ornekTr.value : this.ornekTr,
    ornekForm: ornekForm.present ? ornekForm.value : this.ornekForm,
    altSiralar: altSiralar.present ? altSiralar.value : this.altSiralar,
    sesKelime: sesKelime ?? this.sesKelime,
    sesOrnek: sesOrnek.present ? sesOrnek.value : this.sesOrnek,
  );
  ContentWord copyWithCompanion(WordsCompanion data) {
    return ContentWord(
      id: data.id.present ? data.id.value : this.id,
      en: data.en.present ? data.en.value : this.en,
      tr: data.tr.present ? data.tr.value : this.tr,
      pos: data.pos.present ? data.pos.value : this.pos,
      gorselTip: data.gorselTip.present ? data.gorselTip.value : this.gorselTip,
      gorsel: data.gorsel.present ? data.gorsel.value : this.gorsel,
      kategori: data.kategori.present ? data.kategori.value : this.kategori,
      seviye: data.seviye.present ? data.seviye.value : this.seviye,
      ornekEn: data.ornekEn.present ? data.ornekEn.value : this.ornekEn,
      ornekTr: data.ornekTr.present ? data.ornekTr.value : this.ornekTr,
      ornekForm: data.ornekForm.present ? data.ornekForm.value : this.ornekForm,
      altSiralar: data.altSiralar.present
          ? data.altSiralar.value
          : this.altSiralar,
      sesKelime: data.sesKelime.present ? data.sesKelime.value : this.sesKelime,
      sesOrnek: data.sesOrnek.present ? data.sesOrnek.value : this.sesOrnek,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ContentWord(')
          ..write('id: $id, ')
          ..write('en: $en, ')
          ..write('tr: $tr, ')
          ..write('pos: $pos, ')
          ..write('gorselTip: $gorselTip, ')
          ..write('gorsel: $gorsel, ')
          ..write('kategori: $kategori, ')
          ..write('seviye: $seviye, ')
          ..write('ornekEn: $ornekEn, ')
          ..write('ornekTr: $ornekTr, ')
          ..write('ornekForm: $ornekForm, ')
          ..write('altSiralar: $altSiralar, ')
          ..write('sesKelime: $sesKelime, ')
          ..write('sesOrnek: $sesOrnek')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    en,
    tr,
    pos,
    gorselTip,
    gorsel,
    kategori,
    seviye,
    ornekEn,
    ornekTr,
    ornekForm,
    altSiralar,
    sesKelime,
    sesOrnek,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ContentWord &&
          other.id == this.id &&
          other.en == this.en &&
          other.tr == this.tr &&
          other.pos == this.pos &&
          other.gorselTip == this.gorselTip &&
          other.gorsel == this.gorsel &&
          other.kategori == this.kategori &&
          other.seviye == this.seviye &&
          other.ornekEn == this.ornekEn &&
          other.ornekTr == this.ornekTr &&
          other.ornekForm == this.ornekForm &&
          other.altSiralar == this.altSiralar &&
          other.sesKelime == this.sesKelime &&
          other.sesOrnek == this.sesOrnek);
}

class WordsCompanion extends UpdateCompanion<ContentWord> {
  final Value<String> id;
  final Value<String> en;
  final Value<String> tr;
  final Value<String> pos;
  final Value<String?> gorselTip;
  final Value<String?> gorsel;
  final Value<String> kategori;
  final Value<String> seviye;
  final Value<String?> ornekEn;
  final Value<String?> ornekTr;
  final Value<String?> ornekForm;
  final Value<String?> altSiralar;
  final Value<String> sesKelime;
  final Value<String?> sesOrnek;
  final Value<int> rowid;
  const WordsCompanion({
    this.id = const Value.absent(),
    this.en = const Value.absent(),
    this.tr = const Value.absent(),
    this.pos = const Value.absent(),
    this.gorselTip = const Value.absent(),
    this.gorsel = const Value.absent(),
    this.kategori = const Value.absent(),
    this.seviye = const Value.absent(),
    this.ornekEn = const Value.absent(),
    this.ornekTr = const Value.absent(),
    this.ornekForm = const Value.absent(),
    this.altSiralar = const Value.absent(),
    this.sesKelime = const Value.absent(),
    this.sesOrnek = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WordsCompanion.insert({
    required String id,
    required String en,
    required String tr,
    required String pos,
    this.gorselTip = const Value.absent(),
    this.gorsel = const Value.absent(),
    required String kategori,
    required String seviye,
    this.ornekEn = const Value.absent(),
    this.ornekTr = const Value.absent(),
    this.ornekForm = const Value.absent(),
    this.altSiralar = const Value.absent(),
    required String sesKelime,
    this.sesOrnek = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       en = Value(en),
       tr = Value(tr),
       pos = Value(pos),
       kategori = Value(kategori),
       seviye = Value(seviye),
       sesKelime = Value(sesKelime);
  static Insertable<ContentWord> custom({
    Expression<String>? id,
    Expression<String>? en,
    Expression<String>? tr,
    Expression<String>? pos,
    Expression<String>? gorselTip,
    Expression<String>? gorsel,
    Expression<String>? kategori,
    Expression<String>? seviye,
    Expression<String>? ornekEn,
    Expression<String>? ornekTr,
    Expression<String>? ornekForm,
    Expression<String>? altSiralar,
    Expression<String>? sesKelime,
    Expression<String>? sesOrnek,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (en != null) 'en': en,
      if (tr != null) 'tr': tr,
      if (pos != null) 'pos': pos,
      if (gorselTip != null) 'gorsel_tip': gorselTip,
      if (gorsel != null) 'gorsel': gorsel,
      if (kategori != null) 'kategori': kategori,
      if (seviye != null) 'seviye': seviye,
      if (ornekEn != null) 'ornek_en': ornekEn,
      if (ornekTr != null) 'ornek_tr': ornekTr,
      if (ornekForm != null) 'ornek_form': ornekForm,
      if (altSiralar != null) 'alt_siralar': altSiralar,
      if (sesKelime != null) 'ses_kelime': sesKelime,
      if (sesOrnek != null) 'ses_ornek': sesOrnek,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WordsCompanion copyWith({
    Value<String>? id,
    Value<String>? en,
    Value<String>? tr,
    Value<String>? pos,
    Value<String?>? gorselTip,
    Value<String?>? gorsel,
    Value<String>? kategori,
    Value<String>? seviye,
    Value<String?>? ornekEn,
    Value<String?>? ornekTr,
    Value<String?>? ornekForm,
    Value<String?>? altSiralar,
    Value<String>? sesKelime,
    Value<String?>? sesOrnek,
    Value<int>? rowid,
  }) {
    return WordsCompanion(
      id: id ?? this.id,
      en: en ?? this.en,
      tr: tr ?? this.tr,
      pos: pos ?? this.pos,
      gorselTip: gorselTip ?? this.gorselTip,
      gorsel: gorsel ?? this.gorsel,
      kategori: kategori ?? this.kategori,
      seviye: seviye ?? this.seviye,
      ornekEn: ornekEn ?? this.ornekEn,
      ornekTr: ornekTr ?? this.ornekTr,
      ornekForm: ornekForm ?? this.ornekForm,
      altSiralar: altSiralar ?? this.altSiralar,
      sesKelime: sesKelime ?? this.sesKelime,
      sesOrnek: sesOrnek ?? this.sesOrnek,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (en.present) {
      map['en'] = Variable<String>(en.value);
    }
    if (tr.present) {
      map['tr'] = Variable<String>(tr.value);
    }
    if (pos.present) {
      map['pos'] = Variable<String>(pos.value);
    }
    if (gorselTip.present) {
      map['gorsel_tip'] = Variable<String>(gorselTip.value);
    }
    if (gorsel.present) {
      map['gorsel'] = Variable<String>(gorsel.value);
    }
    if (kategori.present) {
      map['kategori'] = Variable<String>(kategori.value);
    }
    if (seviye.present) {
      map['seviye'] = Variable<String>(seviye.value);
    }
    if (ornekEn.present) {
      map['ornek_en'] = Variable<String>(ornekEn.value);
    }
    if (ornekTr.present) {
      map['ornek_tr'] = Variable<String>(ornekTr.value);
    }
    if (ornekForm.present) {
      map['ornek_form'] = Variable<String>(ornekForm.value);
    }
    if (altSiralar.present) {
      map['alt_siralar'] = Variable<String>(altSiralar.value);
    }
    if (sesKelime.present) {
      map['ses_kelime'] = Variable<String>(sesKelime.value);
    }
    if (sesOrnek.present) {
      map['ses_ornek'] = Variable<String>(sesOrnek.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WordsCompanion(')
          ..write('id: $id, ')
          ..write('en: $en, ')
          ..write('tr: $tr, ')
          ..write('pos: $pos, ')
          ..write('gorselTip: $gorselTip, ')
          ..write('gorsel: $gorsel, ')
          ..write('kategori: $kategori, ')
          ..write('seviye: $seviye, ')
          ..write('ornekEn: $ornekEn, ')
          ..write('ornekTr: $ornekTr, ')
          ..write('ornekForm: $ornekForm, ')
          ..write('altSiralar: $altSiralar, ')
          ..write('sesKelime: $sesKelime, ')
          ..write('sesOrnek: $sesOrnek, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$ContentDatabase extends GeneratedDatabase {
  _$ContentDatabase(QueryExecutor e) : super(e);
  $ContentDatabaseManager get managers => $ContentDatabaseManager(this);
  late final $WordsTable words = $WordsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [words];
}

typedef $$WordsTableCreateCompanionBuilder = WordsCompanion Function({
  required String id,
  required String en,
  required String tr,
  required String pos,
  Value<String?> gorselTip,
  Value<String?> gorsel,
  required String kategori,
  required String seviye,
  Value<String?> ornekEn,
  Value<String?> ornekTr,
  Value<String?> ornekForm,
  Value<String?> altSiralar,
  required String sesKelime,
  Value<String?> sesOrnek,
  Value<int> rowid,
});
typedef $$WordsTableUpdateCompanionBuilder = WordsCompanion Function({
  Value<String> id,
  Value<String> en,
  Value<String> tr,
  Value<String> pos,
  Value<String?> gorselTip,
  Value<String?> gorsel,
  Value<String> kategori,
  Value<String> seviye,
  Value<String?> ornekEn,
  Value<String?> ornekTr,
  Value<String?> ornekForm,
  Value<String?> altSiralar,
  Value<String> sesKelime,
  Value<String?> sesOrnek,
  Value<int> rowid,
});

class $$WordsTableFilterComposer
    extends Composer<_$ContentDatabase, $WordsTable> {
  $$WordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get en => $composableBuilder(
    column: $table.en,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tr => $composableBuilder(
    column: $table.tr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pos => $composableBuilder(
    column: $table.pos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get gorselTip => $composableBuilder(
    column: $table.gorselTip,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get gorsel => $composableBuilder(
    column: $table.gorsel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kategori => $composableBuilder(
    column: $table.kategori,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get seviye => $composableBuilder(
    column: $table.seviye,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ornekEn => $composableBuilder(
    column: $table.ornekEn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ornekTr => $composableBuilder(
    column: $table.ornekTr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ornekForm => $composableBuilder(
    column: $table.ornekForm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get altSiralar => $composableBuilder(
    column: $table.altSiralar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sesKelime => $composableBuilder(
    column: $table.sesKelime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sesOrnek => $composableBuilder(
    column: $table.sesOrnek,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WordsTableOrderingComposer
    extends Composer<_$ContentDatabase, $WordsTable> {
  $$WordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get en => $composableBuilder(
    column: $table.en,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tr => $composableBuilder(
    column: $table.tr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pos => $composableBuilder(
    column: $table.pos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get gorselTip => $composableBuilder(
    column: $table.gorselTip,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get gorsel => $composableBuilder(
    column: $table.gorsel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kategori => $composableBuilder(
    column: $table.kategori,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get seviye => $composableBuilder(
    column: $table.seviye,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ornekEn => $composableBuilder(
    column: $table.ornekEn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ornekTr => $composableBuilder(
    column: $table.ornekTr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ornekForm => $composableBuilder(
    column: $table.ornekForm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get altSiralar => $composableBuilder(
    column: $table.altSiralar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sesKelime => $composableBuilder(
    column: $table.sesKelime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sesOrnek => $composableBuilder(
    column: $table.sesOrnek,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WordsTableAnnotationComposer
    extends Composer<_$ContentDatabase, $WordsTable> {
  $$WordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get en =>
      $composableBuilder(column: $table.en, builder: (column) => column);

  GeneratedColumn<String> get tr =>
      $composableBuilder(column: $table.tr, builder: (column) => column);

  GeneratedColumn<String> get pos =>
      $composableBuilder(column: $table.pos, builder: (column) => column);

  GeneratedColumn<String> get gorselTip =>
      $composableBuilder(column: $table.gorselTip, builder: (column) => column);

  GeneratedColumn<String> get gorsel =>
      $composableBuilder(column: $table.gorsel, builder: (column) => column);

  GeneratedColumn<String> get kategori =>
      $composableBuilder(column: $table.kategori, builder: (column) => column);

  GeneratedColumn<String> get seviye =>
      $composableBuilder(column: $table.seviye, builder: (column) => column);

  GeneratedColumn<String> get ornekEn =>
      $composableBuilder(column: $table.ornekEn, builder: (column) => column);

  GeneratedColumn<String> get ornekTr =>
      $composableBuilder(column: $table.ornekTr, builder: (column) => column);

  GeneratedColumn<String> get ornekForm =>
      $composableBuilder(column: $table.ornekForm, builder: (column) => column);

  GeneratedColumn<String> get altSiralar => $composableBuilder(
    column: $table.altSiralar,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sesKelime =>
      $composableBuilder(column: $table.sesKelime, builder: (column) => column);

  GeneratedColumn<String> get sesOrnek =>
      $composableBuilder(column: $table.sesOrnek, builder: (column) => column);
}

class $$WordsTableTableManager
    extends
        RootTableManager<
          _$ContentDatabase,
          $WordsTable,
          ContentWord,
          $$WordsTableFilterComposer,
          $$WordsTableOrderingComposer,
          $$WordsTableAnnotationComposer,
          $$WordsTableCreateCompanionBuilder,
          $$WordsTableUpdateCompanionBuilder,
          (
            ContentWord,
            BaseReferences<_$ContentDatabase, $WordsTable, ContentWord>,
          ),
          ContentWord,
          PrefetchHooks Function()
        > {
  $$WordsTableTableManager(_$ContentDatabase db, $WordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> en = const Value.absent(),
                Value<String> tr = const Value.absent(),
                Value<String> pos = const Value.absent(),
                Value<String?> gorselTip = const Value.absent(),
                Value<String?> gorsel = const Value.absent(),
                Value<String> kategori = const Value.absent(),
                Value<String> seviye = const Value.absent(),
                Value<String?> ornekEn = const Value.absent(),
                Value<String?> ornekTr = const Value.absent(),
                Value<String?> ornekForm = const Value.absent(),
                Value<String?> altSiralar = const Value.absent(),
                Value<String> sesKelime = const Value.absent(),
                Value<String?> sesOrnek = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WordsCompanion(
                id: id,
                en: en,
                tr: tr,
                pos: pos,
                gorselTip: gorselTip,
                gorsel: gorsel,
                kategori: kategori,
                seviye: seviye,
                ornekEn: ornekEn,
                ornekTr: ornekTr,
                ornekForm: ornekForm,
                altSiralar: altSiralar,
                sesKelime: sesKelime,
                sesOrnek: sesOrnek,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String en,
                required String tr,
                required String pos,
                Value<String?> gorselTip = const Value.absent(),
                Value<String?> gorsel = const Value.absent(),
                required String kategori,
                required String seviye,
                Value<String?> ornekEn = const Value.absent(),
                Value<String?> ornekTr = const Value.absent(),
                Value<String?> ornekForm = const Value.absent(),
                Value<String?> altSiralar = const Value.absent(),
                required String sesKelime,
                Value<String?> sesOrnek = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WordsCompanion.insert(
                id: id,
                en: en,
                tr: tr,
                pos: pos,
                gorselTip: gorselTip,
                gorsel: gorsel,
                kategori: kategori,
                seviye: seviye,
                ornekEn: ornekEn,
                ornekTr: ornekTr,
                ornekForm: ornekForm,
                altSiralar: altSiralar,
                sesKelime: sesKelime,
                sesOrnek: sesOrnek,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WordsTable, ContentWord>(table),
                  BaseReferences<_$ContentDatabase, $WordsTable, ContentWord>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WordsTableProcessedTableManager =
    ProcessedTableManager<
      _$ContentDatabase,
      $WordsTable,
      ContentWord,
      $$WordsTableFilterComposer,
      $$WordsTableOrderingComposer,
      $$WordsTableAnnotationComposer,
      $$WordsTableCreateCompanionBuilder,
      $$WordsTableUpdateCompanionBuilder,
      (
        ContentWord,
        BaseReferences<_$ContentDatabase, $WordsTable, ContentWord>,
      ),
      ContentWord,
      PrefetchHooks Function()
    >;

class $ContentDatabaseManager {
  final _$ContentDatabase _db;
  $ContentDatabaseManager(this._db);
  $$WordsTableTableManager get words =>
      $$WordsTableTableManager(_db, _db.words);
}
