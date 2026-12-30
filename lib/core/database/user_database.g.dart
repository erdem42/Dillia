// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_database.dart';

// ignore_for_file: type=lint
class $UserListsTable extends UserLists
    with TableInfo<$UserListsTable, UserListRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserListsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _adMeta = const VerificationMeta('ad');
  @override
  late final GeneratedColumn<String> ad = GeneratedColumn<String>(
    'ad',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _olusturmaZamaniMeta = const VerificationMeta(
    'olusturmaZamani',
  );
  @override
  late final GeneratedColumn<int> olusturmaZamani = GeneratedColumn<int>(
    'olusturma_zamani',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _guncellemeZamaniMeta = const VerificationMeta(
    'guncellemeZamani',
  );
  @override
  late final GeneratedColumn<int> guncellemeZamani = GeneratedColumn<int>(
    'guncelleme_zamani',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _silindiMeta = const VerificationMeta(
    'silindi',
  );
  @override
  late final GeneratedColumn<bool> silindi = GeneratedColumn<bool>(
    'silindi',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("silindi" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    ad,
    olusturmaZamani,
    guncellemeZamani,
    silindi,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_lists';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserListRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('ad')) {
      context.handle(_adMeta, ad.isAcceptableOrUnknown(data['ad']!, _adMeta));
    } else if (isInserting) {
      context.missing(_adMeta);
    }
    if (data.containsKey('olusturma_zamani')) {
      context.handle(
        _olusturmaZamaniMeta,
        olusturmaZamani.isAcceptableOrUnknown(
          data['olusturma_zamani']!,
          _olusturmaZamaniMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_olusturmaZamaniMeta);
    }
    if (data.containsKey('guncelleme_zamani')) {
      context.handle(
        _guncellemeZamaniMeta,
        guncellemeZamani.isAcceptableOrUnknown(
          data['guncelleme_zamani']!,
          _guncellemeZamaniMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_guncellemeZamaniMeta);
    }
    if (data.containsKey('silindi')) {
      context.handle(
        _silindiMeta,
        silindi.isAcceptableOrUnknown(data['silindi']!, _silindiMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UserListRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserListRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ad: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ad'],
      )!,
      olusturmaZamani: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}olusturma_zamani'],
      )!,
      guncellemeZamani: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}guncelleme_zamani'],
      )!,
      silindi: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}silindi'],
      )!,
    );
  }

  @override
  $UserListsTable createAlias(String alias) {
    return $UserListsTable(attachedDatabase, alias);
  }
}

class UserListRow extends DataClass implements Insertable<UserListRow> {
  final String id;
  final String ad;
  final int olusturmaZamani;
  final int guncellemeZamani;
  final bool silindi;
  const UserListRow({
    required this.id,
    required this.ad,
    required this.olusturmaZamani,
    required this.guncellemeZamani,
    required this.silindi,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['ad'] = Variable<String>(ad);
    map['olusturma_zamani'] = Variable<int>(olusturmaZamani);
    map['guncelleme_zamani'] = Variable<int>(guncellemeZamani);
    map['silindi'] = Variable<bool>(silindi);
    return map;
  }

  UserListsCompanion toCompanion(bool nullToAbsent) {
    return UserListsCompanion(
      id: Value(id),
      ad: Value(ad),
      olusturmaZamani: Value(olusturmaZamani),
      guncellemeZamani: Value(guncellemeZamani),
      silindi: Value(silindi),
    );
  }

  factory UserListRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserListRow(
      id: serializer.fromJson<String>(json['id']),
      ad: serializer.fromJson<String>(json['ad']),
      olusturmaZamani: serializer.fromJson<int>(json['olusturmaZamani']),
      guncellemeZamani: serializer.fromJson<int>(json['guncellemeZamani']),
      silindi: serializer.fromJson<bool>(json['silindi']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'ad': serializer.toJson<String>(ad),
      'olusturmaZamani': serializer.toJson<int>(olusturmaZamani),
      'guncellemeZamani': serializer.toJson<int>(guncellemeZamani),
      'silindi': serializer.toJson<bool>(silindi),
    };
  }

  UserListRow copyWith({
    String? id,
    String? ad,
    int? olusturmaZamani,
    int? guncellemeZamani,
    bool? silindi,
  }) => UserListRow(
    id: id ?? this.id,
    ad: ad ?? this.ad,
    olusturmaZamani: olusturmaZamani ?? this.olusturmaZamani,
    guncellemeZamani: guncellemeZamani ?? this.guncellemeZamani,
    silindi: silindi ?? this.silindi,
  );
  UserListRow copyWithCompanion(UserListsCompanion data) {
    return UserListRow(
      id: data.id.present ? data.id.value : this.id,
      ad: data.ad.present ? data.ad.value : this.ad,
      olusturmaZamani: data.olusturmaZamani.present
          ? data.olusturmaZamani.value
          : this.olusturmaZamani,
      guncellemeZamani: data.guncellemeZamani.present
          ? data.guncellemeZamani.value
          : this.guncellemeZamani,
      silindi: data.silindi.present ? data.silindi.value : this.silindi,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserListRow(')
          ..write('id: $id, ')
          ..write('ad: $ad, ')
          ..write('olusturmaZamani: $olusturmaZamani, ')
          ..write('guncellemeZamani: $guncellemeZamani, ')
          ..write('silindi: $silindi')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, ad, olusturmaZamani, guncellemeZamani, silindi);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserListRow &&
          other.id == this.id &&
          other.ad == this.ad &&
          other.olusturmaZamani == this.olusturmaZamani &&
          other.guncellemeZamani == this.guncellemeZamani &&
          other.silindi == this.silindi);
}

class UserListsCompanion extends UpdateCompanion<UserListRow> {
  final Value<String> id;
  final Value<String> ad;
  final Value<int> olusturmaZamani;
  final Value<int> guncellemeZamani;
  final Value<bool> silindi;
  final Value<int> rowid;
  const UserListsCompanion({
    this.id = const Value.absent(),
    this.ad = const Value.absent(),
    this.olusturmaZamani = const Value.absent(),
    this.guncellemeZamani = const Value.absent(),
    this.silindi = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserListsCompanion.insert({
    required String id,
    required String ad,
    required int olusturmaZamani,
    required int guncellemeZamani,
    this.silindi = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ad = Value(ad),
       olusturmaZamani = Value(olusturmaZamani),
       guncellemeZamani = Value(guncellemeZamani);
  static Insertable<UserListRow> custom({
    Expression<String>? id,
    Expression<String>? ad,
    Expression<int>? olusturmaZamani,
    Expression<int>? guncellemeZamani,
    Expression<bool>? silindi,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ad != null) 'ad': ad,
      if (olusturmaZamani != null) 'olusturma_zamani': olusturmaZamani,
      if (guncellemeZamani != null) 'guncelleme_zamani': guncellemeZamani,
      if (silindi != null) 'silindi': silindi,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserListsCompanion copyWith({
    Value<String>? id,
    Value<String>? ad,
    Value<int>? olusturmaZamani,
    Value<int>? guncellemeZamani,
    Value<bool>? silindi,
    Value<int>? rowid,
  }) {
    return UserListsCompanion(
      id: id ?? this.id,
      ad: ad ?? this.ad,
      olusturmaZamani: olusturmaZamani ?? this.olusturmaZamani,
      guncellemeZamani: guncellemeZamani ?? this.guncellemeZamani,
      silindi: silindi ?? this.silindi,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ad.present) {
      map['ad'] = Variable<String>(ad.value);
    }
    if (olusturmaZamani.present) {
      map['olusturma_zamani'] = Variable<int>(olusturmaZamani.value);
    }
    if (guncellemeZamani.present) {
      map['guncelleme_zamani'] = Variable<int>(guncellemeZamani.value);
    }
    if (silindi.present) {
      map['silindi'] = Variable<bool>(silindi.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserListsCompanion(')
          ..write('id: $id, ')
          ..write('ad: $ad, ')
          ..write('olusturmaZamani: $olusturmaZamani, ')
          ..write('guncellemeZamani: $guncellemeZamani, ')
          ..write('silindi: $silindi, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UserWordsTable extends UserWords
    with TableInfo<$UserWordsTable, UserWordRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserWordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _listeIdMeta = const VerificationMeta(
    'listeId',
  );
  @override
  late final GeneratedColumn<String> listeId = GeneratedColumn<String>(
    'liste_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _notMetniMeta = const VerificationMeta(
    'notMetni',
  );
  @override
  late final GeneratedColumn<String> notMetni = GeneratedColumn<String>(
    'not_metni',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _gorselYoluMeta = const VerificationMeta(
    'gorselYolu',
  );
  @override
  late final GeneratedColumn<String> gorselYolu = GeneratedColumn<String>(
    'gorsel_yolu',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sesYoluMeta = const VerificationMeta(
    'sesYolu',
  );
  @override
  late final GeneratedColumn<String> sesYolu = GeneratedColumn<String>(
    'ses_yolu',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sesTuruMeta = const VerificationMeta(
    'sesTuru',
  );
  @override
  late final GeneratedColumn<String> sesTuru = GeneratedColumn<String>(
    'ses_turu',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _olusturmaZamaniMeta = const VerificationMeta(
    'olusturmaZamani',
  );
  @override
  late final GeneratedColumn<int> olusturmaZamani = GeneratedColumn<int>(
    'olusturma_zamani',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _guncellemeZamaniMeta = const VerificationMeta(
    'guncellemeZamani',
  );
  @override
  late final GeneratedColumn<int> guncellemeZamani = GeneratedColumn<int>(
    'guncelleme_zamani',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _silindiMeta = const VerificationMeta(
    'silindi',
  );
  @override
  late final GeneratedColumn<bool> silindi = GeneratedColumn<bool>(
    'silindi',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("silindi" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    listeId,
    en,
    tr,
    ornekEn,
    ornekTr,
    notMetni,
    gorselYolu,
    sesYolu,
    sesTuru,
    olusturmaZamani,
    guncellemeZamani,
    silindi,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_words';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserWordRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('liste_id')) {
      context.handle(
        _listeIdMeta,
        listeId.isAcceptableOrUnknown(data['liste_id']!, _listeIdMeta),
      );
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
    if (data.containsKey('not_metni')) {
      context.handle(
        _notMetniMeta,
        notMetni.isAcceptableOrUnknown(data['not_metni']!, _notMetniMeta),
      );
    }
    if (data.containsKey('gorsel_yolu')) {
      context.handle(
        _gorselYoluMeta,
        gorselYolu.isAcceptableOrUnknown(data['gorsel_yolu']!, _gorselYoluMeta),
      );
    }
    if (data.containsKey('ses_yolu')) {
      context.handle(
        _sesYoluMeta,
        sesYolu.isAcceptableOrUnknown(data['ses_yolu']!, _sesYoluMeta),
      );
    }
    if (data.containsKey('ses_turu')) {
      context.handle(
        _sesTuruMeta,
        sesTuru.isAcceptableOrUnknown(data['ses_turu']!, _sesTuruMeta),
      );
    }
    if (data.containsKey('olusturma_zamani')) {
      context.handle(
        _olusturmaZamaniMeta,
        olusturmaZamani.isAcceptableOrUnknown(
          data['olusturma_zamani']!,
          _olusturmaZamaniMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_olusturmaZamaniMeta);
    }
    if (data.containsKey('guncelleme_zamani')) {
      context.handle(
        _guncellemeZamaniMeta,
        guncellemeZamani.isAcceptableOrUnknown(
          data['guncelleme_zamani']!,
          _guncellemeZamaniMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_guncellemeZamaniMeta);
    }
    if (data.containsKey('silindi')) {
      context.handle(
        _silindiMeta,
        silindi.isAcceptableOrUnknown(data['silindi']!, _silindiMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UserWordRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserWordRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      listeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}liste_id'],
      ),
      en: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}en'],
      )!,
      tr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tr'],
      )!,
      ornekEn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ornek_en'],
      ),
      ornekTr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ornek_tr'],
      ),
      notMetni: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}not_metni'],
      ),
      gorselYolu: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gorsel_yolu'],
      ),
      sesYolu: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ses_yolu'],
      ),
      sesTuru: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ses_turu'],
      ),
      olusturmaZamani: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}olusturma_zamani'],
      )!,
      guncellemeZamani: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}guncelleme_zamani'],
      )!,
      silindi: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}silindi'],
      )!,
    );
  }

  @override
  $UserWordsTable createAlias(String alias) {
    return $UserWordsTable(attachedDatabase, alias);
  }
}

class UserWordRow extends DataClass implements Insertable<UserWordRow> {
  final String id;
  final String? listeId;
  final String en;
  final String tr;
  final String? ornekEn;
  final String? ornekTr;
  final String? notMetni;
  final String? gorselYolu;
  final String? sesYolu;
  final String? sesTuru;
  final int olusturmaZamani;
  final int guncellemeZamani;
  final bool silindi;
  const UserWordRow({
    required this.id,
    this.listeId,
    required this.en,
    required this.tr,
    this.ornekEn,
    this.ornekTr,
    this.notMetni,
    this.gorselYolu,
    this.sesYolu,
    this.sesTuru,
    required this.olusturmaZamani,
    required this.guncellemeZamani,
    required this.silindi,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || listeId != null) {
      map['liste_id'] = Variable<String>(listeId);
    }
    map['en'] = Variable<String>(en);
    map['tr'] = Variable<String>(tr);
    if (!nullToAbsent || ornekEn != null) {
      map['ornek_en'] = Variable<String>(ornekEn);
    }
    if (!nullToAbsent || ornekTr != null) {
      map['ornek_tr'] = Variable<String>(ornekTr);
    }
    if (!nullToAbsent || notMetni != null) {
      map['not_metni'] = Variable<String>(notMetni);
    }
    if (!nullToAbsent || gorselYolu != null) {
      map['gorsel_yolu'] = Variable<String>(gorselYolu);
    }
    if (!nullToAbsent || sesYolu != null) {
      map['ses_yolu'] = Variable<String>(sesYolu);
    }
    if (!nullToAbsent || sesTuru != null) {
      map['ses_turu'] = Variable<String>(sesTuru);
    }
    map['olusturma_zamani'] = Variable<int>(olusturmaZamani);
    map['guncelleme_zamani'] = Variable<int>(guncellemeZamani);
    map['silindi'] = Variable<bool>(silindi);
    return map;
  }

  UserWordsCompanion toCompanion(bool nullToAbsent) {
    return UserWordsCompanion(
      id: Value(id),
      listeId: listeId == null && nullToAbsent
          ? const Value.absent()
          : Value(listeId),
      en: Value(en),
      tr: Value(tr),
      ornekEn: ornekEn == null && nullToAbsent
          ? const Value.absent()
          : Value(ornekEn),
      ornekTr: ornekTr == null && nullToAbsent
          ? const Value.absent()
          : Value(ornekTr),
      notMetni: notMetni == null && nullToAbsent
          ? const Value.absent()
          : Value(notMetni),
      gorselYolu: gorselYolu == null && nullToAbsent
          ? const Value.absent()
          : Value(gorselYolu),
      sesYolu: sesYolu == null && nullToAbsent
          ? const Value.absent()
          : Value(sesYolu),
      sesTuru: sesTuru == null && nullToAbsent
          ? const Value.absent()
          : Value(sesTuru),
      olusturmaZamani: Value(olusturmaZamani),
      guncellemeZamani: Value(guncellemeZamani),
      silindi: Value(silindi),
    );
  }

  factory UserWordRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserWordRow(
      id: serializer.fromJson<String>(json['id']),
      listeId: serializer.fromJson<String?>(json['listeId']),
      en: serializer.fromJson<String>(json['en']),
      tr: serializer.fromJson<String>(json['tr']),
      ornekEn: serializer.fromJson<String?>(json['ornekEn']),
      ornekTr: serializer.fromJson<String?>(json['ornekTr']),
      notMetni: serializer.fromJson<String?>(json['notMetni']),
      gorselYolu: serializer.fromJson<String?>(json['gorselYolu']),
      sesYolu: serializer.fromJson<String?>(json['sesYolu']),
      sesTuru: serializer.fromJson<String?>(json['sesTuru']),
      olusturmaZamani: serializer.fromJson<int>(json['olusturmaZamani']),
      guncellemeZamani: serializer.fromJson<int>(json['guncellemeZamani']),
      silindi: serializer.fromJson<bool>(json['silindi']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'listeId': serializer.toJson<String?>(listeId),
      'en': serializer.toJson<String>(en),
      'tr': serializer.toJson<String>(tr),
      'ornekEn': serializer.toJson<String?>(ornekEn),
      'ornekTr': serializer.toJson<String?>(ornekTr),
      'notMetni': serializer.toJson<String?>(notMetni),
      'gorselYolu': serializer.toJson<String?>(gorselYolu),
      'sesYolu': serializer.toJson<String?>(sesYolu),
      'sesTuru': serializer.toJson<String?>(sesTuru),
      'olusturmaZamani': serializer.toJson<int>(olusturmaZamani),
      'guncellemeZamani': serializer.toJson<int>(guncellemeZamani),
      'silindi': serializer.toJson<bool>(silindi),
    };
  }

  UserWordRow copyWith({
    String? id,
    Value<String?> listeId = const Value.absent(),
    String? en,
    String? tr,
    Value<String?> ornekEn = const Value.absent(),
    Value<String?> ornekTr = const Value.absent(),
    Value<String?> notMetni = const Value.absent(),
    Value<String?> gorselYolu = const Value.absent(),
    Value<String?> sesYolu = const Value.absent(),
    Value<String?> sesTuru = const Value.absent(),
    int? olusturmaZamani,
    int? guncellemeZamani,
    bool? silindi,
  }) => UserWordRow(
    id: id ?? this.id,
    listeId: listeId.present ? listeId.value : this.listeId,
    en: en ?? this.en,
    tr: tr ?? this.tr,
    ornekEn: ornekEn.present ? ornekEn.value : this.ornekEn,
    ornekTr: ornekTr.present ? ornekTr.value : this.ornekTr,
    notMetni: notMetni.present ? notMetni.value : this.notMetni,
    gorselYolu: gorselYolu.present ? gorselYolu.value : this.gorselYolu,
    sesYolu: sesYolu.present ? sesYolu.value : this.sesYolu,
    sesTuru: sesTuru.present ? sesTuru.value : this.sesTuru,
    olusturmaZamani: olusturmaZamani ?? this.olusturmaZamani,
    guncellemeZamani: guncellemeZamani ?? this.guncellemeZamani,
    silindi: silindi ?? this.silindi,
  );
  UserWordRow copyWithCompanion(UserWordsCompanion data) {
    return UserWordRow(
      id: data.id.present ? data.id.value : this.id,
      listeId: data.listeId.present ? data.listeId.value : this.listeId,
      en: data.en.present ? data.en.value : this.en,
      tr: data.tr.present ? data.tr.value : this.tr,
      ornekEn: data.ornekEn.present ? data.ornekEn.value : this.ornekEn,
      ornekTr: data.ornekTr.present ? data.ornekTr.value : this.ornekTr,
      notMetni: data.notMetni.present ? data.notMetni.value : this.notMetni,
      gorselYolu: data.gorselYolu.present
          ? data.gorselYolu.value
          : this.gorselYolu,
      sesYolu: data.sesYolu.present ? data.sesYolu.value : this.sesYolu,
      sesTuru: data.sesTuru.present ? data.sesTuru.value : this.sesTuru,
      olusturmaZamani: data.olusturmaZamani.present
          ? data.olusturmaZamani.value
          : this.olusturmaZamani,
      guncellemeZamani: data.guncellemeZamani.present
          ? data.guncellemeZamani.value
          : this.guncellemeZamani,
      silindi: data.silindi.present ? data.silindi.value : this.silindi,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserWordRow(')
          ..write('id: $id, ')
          ..write('listeId: $listeId, ')
          ..write('en: $en, ')
          ..write('tr: $tr, ')
          ..write('ornekEn: $ornekEn, ')
          ..write('ornekTr: $ornekTr, ')
          ..write('notMetni: $notMetni, ')
          ..write('gorselYolu: $gorselYolu, ')
          ..write('sesYolu: $sesYolu, ')
          ..write('sesTuru: $sesTuru, ')
          ..write('olusturmaZamani: $olusturmaZamani, ')
          ..write('guncellemeZamani: $guncellemeZamani, ')
          ..write('silindi: $silindi')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    listeId,
    en,
    tr,
    ornekEn,
    ornekTr,
    notMetni,
    gorselYolu,
    sesYolu,
    sesTuru,
    olusturmaZamani,
    guncellemeZamani,
    silindi,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserWordRow &&
          other.id == this.id &&
          other.listeId == this.listeId &&
          other.en == this.en &&
          other.tr == this.tr &&
          other.ornekEn == this.ornekEn &&
          other.ornekTr == this.ornekTr &&
          other.notMetni == this.notMetni &&
          other.gorselYolu == this.gorselYolu &&
          other.sesYolu == this.sesYolu &&
          other.sesTuru == this.sesTuru &&
          other.olusturmaZamani == this.olusturmaZamani &&
          other.guncellemeZamani == this.guncellemeZamani &&
          other.silindi == this.silindi);
}

class UserWordsCompanion extends UpdateCompanion<UserWordRow> {
  final Value<String> id;
  final Value<String?> listeId;
  final Value<String> en;
  final Value<String> tr;
  final Value<String?> ornekEn;
  final Value<String?> ornekTr;
  final Value<String?> notMetni;
  final Value<String?> gorselYolu;
  final Value<String?> sesYolu;
  final Value<String?> sesTuru;
  final Value<int> olusturmaZamani;
  final Value<int> guncellemeZamani;
  final Value<bool> silindi;
  final Value<int> rowid;
  const UserWordsCompanion({
    this.id = const Value.absent(),
    this.listeId = const Value.absent(),
    this.en = const Value.absent(),
    this.tr = const Value.absent(),
    this.ornekEn = const Value.absent(),
    this.ornekTr = const Value.absent(),
    this.notMetni = const Value.absent(),
    this.gorselYolu = const Value.absent(),
    this.sesYolu = const Value.absent(),
    this.sesTuru = const Value.absent(),
    this.olusturmaZamani = const Value.absent(),
    this.guncellemeZamani = const Value.absent(),
    this.silindi = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserWordsCompanion.insert({
    required String id,
    this.listeId = const Value.absent(),
    required String en,
    required String tr,
    this.ornekEn = const Value.absent(),
    this.ornekTr = const Value.absent(),
    this.notMetni = const Value.absent(),
    this.gorselYolu = const Value.absent(),
    this.sesYolu = const Value.absent(),
    this.sesTuru = const Value.absent(),
    required int olusturmaZamani,
    required int guncellemeZamani,
    this.silindi = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       en = Value(en),
       tr = Value(tr),
       olusturmaZamani = Value(olusturmaZamani),
       guncellemeZamani = Value(guncellemeZamani);
  static Insertable<UserWordRow> custom({
    Expression<String>? id,
    Expression<String>? listeId,
    Expression<String>? en,
    Expression<String>? tr,
    Expression<String>? ornekEn,
    Expression<String>? ornekTr,
    Expression<String>? notMetni,
    Expression<String>? gorselYolu,
    Expression<String>? sesYolu,
    Expression<String>? sesTuru,
    Expression<int>? olusturmaZamani,
    Expression<int>? guncellemeZamani,
    Expression<bool>? silindi,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (listeId != null) 'liste_id': listeId,
      if (en != null) 'en': en,
      if (tr != null) 'tr': tr,
      if (ornekEn != null) 'ornek_en': ornekEn,
      if (ornekTr != null) 'ornek_tr': ornekTr,
      if (notMetni != null) 'not_metni': notMetni,
      if (gorselYolu != null) 'gorsel_yolu': gorselYolu,
      if (sesYolu != null) 'ses_yolu': sesYolu,
      if (sesTuru != null) 'ses_turu': sesTuru,
      if (olusturmaZamani != null) 'olusturma_zamani': olusturmaZamani,
      if (guncellemeZamani != null) 'guncelleme_zamani': guncellemeZamani,
      if (silindi != null) 'silindi': silindi,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserWordsCompanion copyWith({
    Value<String>? id,
    Value<String?>? listeId,
    Value<String>? en,
    Value<String>? tr,
    Value<String?>? ornekEn,
    Value<String?>? ornekTr,
    Value<String?>? notMetni,
    Value<String?>? gorselYolu,
    Value<String?>? sesYolu,
    Value<String?>? sesTuru,
    Value<int>? olusturmaZamani,
    Value<int>? guncellemeZamani,
    Value<bool>? silindi,
    Value<int>? rowid,
  }) {
    return UserWordsCompanion(
      id: id ?? this.id,
      listeId: listeId ?? this.listeId,
      en: en ?? this.en,
      tr: tr ?? this.tr,
      ornekEn: ornekEn ?? this.ornekEn,
      ornekTr: ornekTr ?? this.ornekTr,
      notMetni: notMetni ?? this.notMetni,
      gorselYolu: gorselYolu ?? this.gorselYolu,
      sesYolu: sesYolu ?? this.sesYolu,
      sesTuru: sesTuru ?? this.sesTuru,
      olusturmaZamani: olusturmaZamani ?? this.olusturmaZamani,
      guncellemeZamani: guncellemeZamani ?? this.guncellemeZamani,
      silindi: silindi ?? this.silindi,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (listeId.present) {
      map['liste_id'] = Variable<String>(listeId.value);
    }
    if (en.present) {
      map['en'] = Variable<String>(en.value);
    }
    if (tr.present) {
      map['tr'] = Variable<String>(tr.value);
    }
    if (ornekEn.present) {
      map['ornek_en'] = Variable<String>(ornekEn.value);
    }
    if (ornekTr.present) {
      map['ornek_tr'] = Variable<String>(ornekTr.value);
    }
    if (notMetni.present) {
      map['not_metni'] = Variable<String>(notMetni.value);
    }
    if (gorselYolu.present) {
      map['gorsel_yolu'] = Variable<String>(gorselYolu.value);
    }
    if (sesYolu.present) {
      map['ses_yolu'] = Variable<String>(sesYolu.value);
    }
    if (sesTuru.present) {
      map['ses_turu'] = Variable<String>(sesTuru.value);
    }
    if (olusturmaZamani.present) {
      map['olusturma_zamani'] = Variable<int>(olusturmaZamani.value);
    }
    if (guncellemeZamani.present) {
      map['guncelleme_zamani'] = Variable<int>(guncellemeZamani.value);
    }
    if (silindi.present) {
      map['silindi'] = Variable<bool>(silindi.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserWordsCompanion(')
          ..write('id: $id, ')
          ..write('listeId: $listeId, ')
          ..write('en: $en, ')
          ..write('tr: $tr, ')
          ..write('ornekEn: $ornekEn, ')
          ..write('ornekTr: $ornekTr, ')
          ..write('notMetni: $notMetni, ')
          ..write('gorselYolu: $gorselYolu, ')
          ..write('sesYolu: $sesYolu, ')
          ..write('sesTuru: $sesTuru, ')
          ..write('olusturmaZamani: $olusturmaZamani, ')
          ..write('guncellemeZamani: $guncellemeZamani, ')
          ..write('silindi: $silindi, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WordProgressTable extends WordProgress
    with TableInfo<$WordProgressTable, WordProgressRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WordProgressTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _kelimeIdMeta = const VerificationMeta(
    'kelimeId',
  );
  @override
  late final GeneratedColumn<String> kelimeId = GeneratedColumn<String>(
    'kelime_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kaynakMeta = const VerificationMeta('kaynak');
  @override
  late final GeneratedColumn<String> kaynak = GeneratedColumn<String>(
    'kaynak',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ilkOgrenmeBittiMeta = const VerificationMeta(
    'ilkOgrenmeBitti',
  );
  @override
  late final GeneratedColumn<bool> ilkOgrenmeBitti = GeneratedColumn<bool>(
    'ilk_ogrenme_bitti',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("ilk_ogrenme_bitti" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dogruSayaciMeta = const VerificationMeta(
    'dogruSayaci',
  );
  @override
  late final GeneratedColumn<int> dogruSayaci = GeneratedColumn<int>(
    'dogru_sayaci',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _yanlisSayisiMeta = const VerificationMeta(
    'yanlisSayisi',
  );
  @override
  late final GeneratedColumn<int> yanlisSayisi = GeneratedColumn<int>(
    'yanlis_sayisi',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _zorMeta = const VerificationMeta('zor');
  @override
  late final GeneratedColumn<bool> zor = GeneratedColumn<bool>(
    'zor',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("zor" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dinlenmeBitisMeta = const VerificationMeta(
    'dinlenmeBitis',
  );
  @override
  late final GeneratedColumn<int> dinlenmeBitis = GeneratedColumn<int>(
    'dinlenme_bitis',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fsrsDurumuMeta = const VerificationMeta(
    'fsrsDurumu',
  );
  @override
  late final GeneratedColumn<String> fsrsDurumu = GeneratedColumn<String>(
    'fsrs_durumu',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _siradakiTekrarMeta = const VerificationMeta(
    'siradakiTekrar',
  );
  @override
  late final GeneratedColumn<int> siradakiTekrar = GeneratedColumn<int>(
    'siradaki_tekrar',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sonEgzersizMeta = const VerificationMeta(
    'sonEgzersiz',
  );
  @override
  late final GeneratedColumn<String> sonEgzersiz = GeneratedColumn<String>(
    'son_egzersiz',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _guncellemeZamaniMeta = const VerificationMeta(
    'guncellemeZamani',
  );
  @override
  late final GeneratedColumn<int> guncellemeZamani = GeneratedColumn<int>(
    'guncelleme_zamani',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    kelimeId,
    kaynak,
    ilkOgrenmeBitti,
    dogruSayaci,
    yanlisSayisi,
    zor,
    dinlenmeBitis,
    fsrsDurumu,
    siradakiTekrar,
    sonEgzersiz,
    guncellemeZamani,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'word_progress';
  @override
  VerificationContext validateIntegrity(
    Insertable<WordProgressRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('kelime_id')) {
      context.handle(
        _kelimeIdMeta,
        kelimeId.isAcceptableOrUnknown(data['kelime_id']!, _kelimeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_kelimeIdMeta);
    }
    if (data.containsKey('kaynak')) {
      context.handle(
        _kaynakMeta,
        kaynak.isAcceptableOrUnknown(data['kaynak']!, _kaynakMeta),
      );
    } else if (isInserting) {
      context.missing(_kaynakMeta);
    }
    if (data.containsKey('ilk_ogrenme_bitti')) {
      context.handle(
        _ilkOgrenmeBittiMeta,
        ilkOgrenmeBitti.isAcceptableOrUnknown(
          data['ilk_ogrenme_bitti']!,
          _ilkOgrenmeBittiMeta,
        ),
      );
    }
    if (data.containsKey('dogru_sayaci')) {
      context.handle(
        _dogruSayaciMeta,
        dogruSayaci.isAcceptableOrUnknown(
          data['dogru_sayaci']!,
          _dogruSayaciMeta,
        ),
      );
    }
    if (data.containsKey('yanlis_sayisi')) {
      context.handle(
        _yanlisSayisiMeta,
        yanlisSayisi.isAcceptableOrUnknown(
          data['yanlis_sayisi']!,
          _yanlisSayisiMeta,
        ),
      );
    }
    if (data.containsKey('zor')) {
      context.handle(
        _zorMeta,
        zor.isAcceptableOrUnknown(data['zor']!, _zorMeta),
      );
    }
    if (data.containsKey('dinlenme_bitis')) {
      context.handle(
        _dinlenmeBitisMeta,
        dinlenmeBitis.isAcceptableOrUnknown(
          data['dinlenme_bitis']!,
          _dinlenmeBitisMeta,
        ),
      );
    }
    if (data.containsKey('fsrs_durumu')) {
      context.handle(
        _fsrsDurumuMeta,
        fsrsDurumu.isAcceptableOrUnknown(data['fsrs_durumu']!, _fsrsDurumuMeta),
      );
    }
    if (data.containsKey('siradaki_tekrar')) {
      context.handle(
        _siradakiTekrarMeta,
        siradakiTekrar.isAcceptableOrUnknown(
          data['siradaki_tekrar']!,
          _siradakiTekrarMeta,
        ),
      );
    }
    if (data.containsKey('son_egzersiz')) {
      context.handle(
        _sonEgzersizMeta,
        sonEgzersiz.isAcceptableOrUnknown(
          data['son_egzersiz']!,
          _sonEgzersizMeta,
        ),
      );
    }
    if (data.containsKey('guncelleme_zamani')) {
      context.handle(
        _guncellemeZamaniMeta,
        guncellemeZamani.isAcceptableOrUnknown(
          data['guncelleme_zamani']!,
          _guncellemeZamaniMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_guncellemeZamaniMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {kelimeId};
  @override
  WordProgressRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WordProgressRow(
      kelimeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kelime_id'],
      )!,
      kaynak: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kaynak'],
      )!,
      ilkOgrenmeBitti: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}ilk_ogrenme_bitti'],
      )!,
      dogruSayaci: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dogru_sayaci'],
      )!,
      yanlisSayisi: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}yanlis_sayisi'],
      )!,
      zor: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}zor'],
      )!,
      dinlenmeBitis: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dinlenme_bitis'],
      ),
      fsrsDurumu: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fsrs_durumu'],
      ),
      siradakiTekrar: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}siradaki_tekrar'],
      ),
      sonEgzersiz: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}son_egzersiz'],
      ),
      guncellemeZamani: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}guncelleme_zamani'],
      )!,
    );
  }

  @override
  $WordProgressTable createAlias(String alias) {
    return $WordProgressTable(attachedDatabase, alias);
  }
}

class WordProgressRow extends DataClass implements Insertable<WordProgressRow> {
  final String kelimeId;
  final String kaynak;
  final bool ilkOgrenmeBitti;
  final int dogruSayaci;
  final int yanlisSayisi;
  final bool zor;
  final int? dinlenmeBitis;
  final String? fsrsDurumu;
  final int? siradakiTekrar;
  final String? sonEgzersiz;
  final int guncellemeZamani;
  const WordProgressRow({
    required this.kelimeId,
    required this.kaynak,
    required this.ilkOgrenmeBitti,
    required this.dogruSayaci,
    required this.yanlisSayisi,
    required this.zor,
    this.dinlenmeBitis,
    this.fsrsDurumu,
    this.siradakiTekrar,
    this.sonEgzersiz,
    required this.guncellemeZamani,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['kelime_id'] = Variable<String>(kelimeId);
    map['kaynak'] = Variable<String>(kaynak);
    map['ilk_ogrenme_bitti'] = Variable<bool>(ilkOgrenmeBitti);
    map['dogru_sayaci'] = Variable<int>(dogruSayaci);
    map['yanlis_sayisi'] = Variable<int>(yanlisSayisi);
    map['zor'] = Variable<bool>(zor);
    if (!nullToAbsent || dinlenmeBitis != null) {
      map['dinlenme_bitis'] = Variable<int>(dinlenmeBitis);
    }
    if (!nullToAbsent || fsrsDurumu != null) {
      map['fsrs_durumu'] = Variable<String>(fsrsDurumu);
    }
    if (!nullToAbsent || siradakiTekrar != null) {
      map['siradaki_tekrar'] = Variable<int>(siradakiTekrar);
    }
    if (!nullToAbsent || sonEgzersiz != null) {
      map['son_egzersiz'] = Variable<String>(sonEgzersiz);
    }
    map['guncelleme_zamani'] = Variable<int>(guncellemeZamani);
    return map;
  }

  WordProgressCompanion toCompanion(bool nullToAbsent) {
    return WordProgressCompanion(
      kelimeId: Value(kelimeId),
      kaynak: Value(kaynak),
      ilkOgrenmeBitti: Value(ilkOgrenmeBitti),
      dogruSayaci: Value(dogruSayaci),
      yanlisSayisi: Value(yanlisSayisi),
      zor: Value(zor),
      dinlenmeBitis: dinlenmeBitis == null && nullToAbsent
          ? const Value.absent()
          : Value(dinlenmeBitis),
      fsrsDurumu: fsrsDurumu == null && nullToAbsent
          ? const Value.absent()
          : Value(fsrsDurumu),
      siradakiTekrar: siradakiTekrar == null && nullToAbsent
          ? const Value.absent()
          : Value(siradakiTekrar),
      sonEgzersiz: sonEgzersiz == null && nullToAbsent
          ? const Value.absent()
          : Value(sonEgzersiz),
      guncellemeZamani: Value(guncellemeZamani),
    );
  }

  factory WordProgressRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WordProgressRow(
      kelimeId: serializer.fromJson<String>(json['kelimeId']),
      kaynak: serializer.fromJson<String>(json['kaynak']),
      ilkOgrenmeBitti: serializer.fromJson<bool>(json['ilkOgrenmeBitti']),
      dogruSayaci: serializer.fromJson<int>(json['dogruSayaci']),
      yanlisSayisi: serializer.fromJson<int>(json['yanlisSayisi']),
      zor: serializer.fromJson<bool>(json['zor']),
      dinlenmeBitis: serializer.fromJson<int?>(json['dinlenmeBitis']),
      fsrsDurumu: serializer.fromJson<String?>(json['fsrsDurumu']),
      siradakiTekrar: serializer.fromJson<int?>(json['siradakiTekrar']),
      sonEgzersiz: serializer.fromJson<String?>(json['sonEgzersiz']),
      guncellemeZamani: serializer.fromJson<int>(json['guncellemeZamani']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'kelimeId': serializer.toJson<String>(kelimeId),
      'kaynak': serializer.toJson<String>(kaynak),
      'ilkOgrenmeBitti': serializer.toJson<bool>(ilkOgrenmeBitti),
      'dogruSayaci': serializer.toJson<int>(dogruSayaci),
      'yanlisSayisi': serializer.toJson<int>(yanlisSayisi),
      'zor': serializer.toJson<bool>(zor),
      'dinlenmeBitis': serializer.toJson<int?>(dinlenmeBitis),
      'fsrsDurumu': serializer.toJson<String?>(fsrsDurumu),
      'siradakiTekrar': serializer.toJson<int?>(siradakiTekrar),
      'sonEgzersiz': serializer.toJson<String?>(sonEgzersiz),
      'guncellemeZamani': serializer.toJson<int>(guncellemeZamani),
    };
  }

  WordProgressRow copyWith({
    String? kelimeId,
    String? kaynak,
    bool? ilkOgrenmeBitti,
    int? dogruSayaci,
    int? yanlisSayisi,
    bool? zor,
    Value<int?> dinlenmeBitis = const Value.absent(),
    Value<String?> fsrsDurumu = const Value.absent(),
    Value<int?> siradakiTekrar = const Value.absent(),
    Value<String?> sonEgzersiz = const Value.absent(),
    int? guncellemeZamani,
  }) => WordProgressRow(
    kelimeId: kelimeId ?? this.kelimeId,
    kaynak: kaynak ?? this.kaynak,
    ilkOgrenmeBitti: ilkOgrenmeBitti ?? this.ilkOgrenmeBitti,
    dogruSayaci: dogruSayaci ?? this.dogruSayaci,
    yanlisSayisi: yanlisSayisi ?? this.yanlisSayisi,
    zor: zor ?? this.zor,
    dinlenmeBitis: dinlenmeBitis.present
        ? dinlenmeBitis.value
        : this.dinlenmeBitis,
    fsrsDurumu: fsrsDurumu.present ? fsrsDurumu.value : this.fsrsDurumu,
    siradakiTekrar: siradakiTekrar.present
        ? siradakiTekrar.value
        : this.siradakiTekrar,
    sonEgzersiz: sonEgzersiz.present ? sonEgzersiz.value : this.sonEgzersiz,
    guncellemeZamani: guncellemeZamani ?? this.guncellemeZamani,
  );
  WordProgressRow copyWithCompanion(WordProgressCompanion data) {
    return WordProgressRow(
      kelimeId: data.kelimeId.present ? data.kelimeId.value : this.kelimeId,
      kaynak: data.kaynak.present ? data.kaynak.value : this.kaynak,
      ilkOgrenmeBitti: data.ilkOgrenmeBitti.present
          ? data.ilkOgrenmeBitti.value
          : this.ilkOgrenmeBitti,
      dogruSayaci: data.dogruSayaci.present
          ? data.dogruSayaci.value
          : this.dogruSayaci,
      yanlisSayisi: data.yanlisSayisi.present
          ? data.yanlisSayisi.value
          : this.yanlisSayisi,
      zor: data.zor.present ? data.zor.value : this.zor,
      dinlenmeBitis: data.dinlenmeBitis.present
          ? data.dinlenmeBitis.value
          : this.dinlenmeBitis,
      fsrsDurumu: data.fsrsDurumu.present
          ? data.fsrsDurumu.value
          : this.fsrsDurumu,
      siradakiTekrar: data.siradakiTekrar.present
          ? data.siradakiTekrar.value
          : this.siradakiTekrar,
      sonEgzersiz: data.sonEgzersiz.present
          ? data.sonEgzersiz.value
          : this.sonEgzersiz,
      guncellemeZamani: data.guncellemeZamani.present
          ? data.guncellemeZamani.value
          : this.guncellemeZamani,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WordProgressRow(')
          ..write('kelimeId: $kelimeId, ')
          ..write('kaynak: $kaynak, ')
          ..write('ilkOgrenmeBitti: $ilkOgrenmeBitti, ')
          ..write('dogruSayaci: $dogruSayaci, ')
          ..write('yanlisSayisi: $yanlisSayisi, ')
          ..write('zor: $zor, ')
          ..write('dinlenmeBitis: $dinlenmeBitis, ')
          ..write('fsrsDurumu: $fsrsDurumu, ')
          ..write('siradakiTekrar: $siradakiTekrar, ')
          ..write('sonEgzersiz: $sonEgzersiz, ')
          ..write('guncellemeZamani: $guncellemeZamani')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    kelimeId,
    kaynak,
    ilkOgrenmeBitti,
    dogruSayaci,
    yanlisSayisi,
    zor,
    dinlenmeBitis,
    fsrsDurumu,
    siradakiTekrar,
    sonEgzersiz,
    guncellemeZamani,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WordProgressRow &&
          other.kelimeId == this.kelimeId &&
          other.kaynak == this.kaynak &&
          other.ilkOgrenmeBitti == this.ilkOgrenmeBitti &&
          other.dogruSayaci == this.dogruSayaci &&
          other.yanlisSayisi == this.yanlisSayisi &&
          other.zor == this.zor &&
          other.dinlenmeBitis == this.dinlenmeBitis &&
          other.fsrsDurumu == this.fsrsDurumu &&
          other.siradakiTekrar == this.siradakiTekrar &&
          other.sonEgzersiz == this.sonEgzersiz &&
          other.guncellemeZamani == this.guncellemeZamani);
}

class WordProgressCompanion extends UpdateCompanion<WordProgressRow> {
  final Value<String> kelimeId;
  final Value<String> kaynak;
  final Value<bool> ilkOgrenmeBitti;
  final Value<int> dogruSayaci;
  final Value<int> yanlisSayisi;
  final Value<bool> zor;
  final Value<int?> dinlenmeBitis;
  final Value<String?> fsrsDurumu;
  final Value<int?> siradakiTekrar;
  final Value<String?> sonEgzersiz;
  final Value<int> guncellemeZamani;
  final Value<int> rowid;
  const WordProgressCompanion({
    this.kelimeId = const Value.absent(),
    this.kaynak = const Value.absent(),
    this.ilkOgrenmeBitti = const Value.absent(),
    this.dogruSayaci = const Value.absent(),
    this.yanlisSayisi = const Value.absent(),
    this.zor = const Value.absent(),
    this.dinlenmeBitis = const Value.absent(),
    this.fsrsDurumu = const Value.absent(),
    this.siradakiTekrar = const Value.absent(),
    this.sonEgzersiz = const Value.absent(),
    this.guncellemeZamani = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WordProgressCompanion.insert({
    required String kelimeId,
    required String kaynak,
    this.ilkOgrenmeBitti = const Value.absent(),
    this.dogruSayaci = const Value.absent(),
    this.yanlisSayisi = const Value.absent(),
    this.zor = const Value.absent(),
    this.dinlenmeBitis = const Value.absent(),
    this.fsrsDurumu = const Value.absent(),
    this.siradakiTekrar = const Value.absent(),
    this.sonEgzersiz = const Value.absent(),
    required int guncellemeZamani,
    this.rowid = const Value.absent(),
  }) : kelimeId = Value(kelimeId),
       kaynak = Value(kaynak),
       guncellemeZamani = Value(guncellemeZamani);
  static Insertable<WordProgressRow> custom({
    Expression<String>? kelimeId,
    Expression<String>? kaynak,
    Expression<bool>? ilkOgrenmeBitti,
    Expression<int>? dogruSayaci,
    Expression<int>? yanlisSayisi,
    Expression<bool>? zor,
    Expression<int>? dinlenmeBitis,
    Expression<String>? fsrsDurumu,
    Expression<int>? siradakiTekrar,
    Expression<String>? sonEgzersiz,
    Expression<int>? guncellemeZamani,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (kelimeId != null) 'kelime_id': kelimeId,
      if (kaynak != null) 'kaynak': kaynak,
      if (ilkOgrenmeBitti != null) 'ilk_ogrenme_bitti': ilkOgrenmeBitti,
      if (dogruSayaci != null) 'dogru_sayaci': dogruSayaci,
      if (yanlisSayisi != null) 'yanlis_sayisi': yanlisSayisi,
      if (zor != null) 'zor': zor,
      if (dinlenmeBitis != null) 'dinlenme_bitis': dinlenmeBitis,
      if (fsrsDurumu != null) 'fsrs_durumu': fsrsDurumu,
      if (siradakiTekrar != null) 'siradaki_tekrar': siradakiTekrar,
      if (sonEgzersiz != null) 'son_egzersiz': sonEgzersiz,
      if (guncellemeZamani != null) 'guncelleme_zamani': guncellemeZamani,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WordProgressCompanion copyWith({
    Value<String>? kelimeId,
    Value<String>? kaynak,
    Value<bool>? ilkOgrenmeBitti,
    Value<int>? dogruSayaci,
    Value<int>? yanlisSayisi,
    Value<bool>? zor,
    Value<int?>? dinlenmeBitis,
    Value<String?>? fsrsDurumu,
    Value<int?>? siradakiTekrar,
    Value<String?>? sonEgzersiz,
    Value<int>? guncellemeZamani,
    Value<int>? rowid,
  }) {
    return WordProgressCompanion(
      kelimeId: kelimeId ?? this.kelimeId,
      kaynak: kaynak ?? this.kaynak,
      ilkOgrenmeBitti: ilkOgrenmeBitti ?? this.ilkOgrenmeBitti,
      dogruSayaci: dogruSayaci ?? this.dogruSayaci,
      yanlisSayisi: yanlisSayisi ?? this.yanlisSayisi,
      zor: zor ?? this.zor,
      dinlenmeBitis: dinlenmeBitis ?? this.dinlenmeBitis,
      fsrsDurumu: fsrsDurumu ?? this.fsrsDurumu,
      siradakiTekrar: siradakiTekrar ?? this.siradakiTekrar,
      sonEgzersiz: sonEgzersiz ?? this.sonEgzersiz,
      guncellemeZamani: guncellemeZamani ?? this.guncellemeZamani,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (kelimeId.present) {
      map['kelime_id'] = Variable<String>(kelimeId.value);
    }
    if (kaynak.present) {
      map['kaynak'] = Variable<String>(kaynak.value);
    }
    if (ilkOgrenmeBitti.present) {
      map['ilk_ogrenme_bitti'] = Variable<bool>(ilkOgrenmeBitti.value);
    }
    if (dogruSayaci.present) {
      map['dogru_sayaci'] = Variable<int>(dogruSayaci.value);
    }
    if (yanlisSayisi.present) {
      map['yanlis_sayisi'] = Variable<int>(yanlisSayisi.value);
    }
    if (zor.present) {
      map['zor'] = Variable<bool>(zor.value);
    }
    if (dinlenmeBitis.present) {
      map['dinlenme_bitis'] = Variable<int>(dinlenmeBitis.value);
    }
    if (fsrsDurumu.present) {
      map['fsrs_durumu'] = Variable<String>(fsrsDurumu.value);
    }
    if (siradakiTekrar.present) {
      map['siradaki_tekrar'] = Variable<int>(siradakiTekrar.value);
    }
    if (sonEgzersiz.present) {
      map['son_egzersiz'] = Variable<String>(sonEgzersiz.value);
    }
    if (guncellemeZamani.present) {
      map['guncelleme_zamani'] = Variable<int>(guncellemeZamani.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WordProgressCompanion(')
          ..write('kelimeId: $kelimeId, ')
          ..write('kaynak: $kaynak, ')
          ..write('ilkOgrenmeBitti: $ilkOgrenmeBitti, ')
          ..write('dogruSayaci: $dogruSayaci, ')
          ..write('yanlisSayisi: $yanlisSayisi, ')
          ..write('zor: $zor, ')
          ..write('dinlenmeBitis: $dinlenmeBitis, ')
          ..write('fsrsDurumu: $fsrsDurumu, ')
          ..write('siradakiTekrar: $siradakiTekrar, ')
          ..write('sonEgzersiz: $sonEgzersiz, ')
          ..write('guncellemeZamani: $guncellemeZamani, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TekrarOlaylariTable extends TekrarOlaylari
    with TableInfo<$TekrarOlaylariTable, TekrarOlayiRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TekrarOlaylariTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _olayIdMeta = const VerificationMeta('olayId');
  @override
  late final GeneratedColumn<String> olayId = GeneratedColumn<String>(
    'olay_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cihazIdMeta = const VerificationMeta(
    'cihazId',
  );
  @override
  late final GeneratedColumn<String> cihazId = GeneratedColumn<String>(
    'cihaz_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cihazSiraMeta = const VerificationMeta(
    'cihazSira',
  );
  @override
  late final GeneratedColumn<int> cihazSira = GeneratedColumn<int>(
    'cihaz_sira',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cihazZamaniMeta = const VerificationMeta(
    'cihazZamani',
  );
  @override
  late final GeneratedColumn<int> cihazZamani = GeneratedColumn<int>(
    'cihaz_zamani',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _yerelGunMeta = const VerificationMeta(
    'yerelGun',
  );
  @override
  late final GeneratedColumn<String> yerelGun = GeneratedColumn<String>(
    'yerel_gun',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sunucuZamaniMeta = const VerificationMeta(
    'sunucuZamani',
  );
  @override
  late final GeneratedColumn<int> sunucuZamani = GeneratedColumn<int>(
    'sunucu_zamani',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kelimeIdMeta = const VerificationMeta(
    'kelimeId',
  );
  @override
  late final GeneratedColumn<String> kelimeId = GeneratedColumn<String>(
    'kelime_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kaynakMeta = const VerificationMeta('kaynak');
  @override
  late final GeneratedColumn<String> kaynak = GeneratedColumn<String>(
    'kaynak',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _turMeta = const VerificationMeta('tur');
  @override
  late final GeneratedColumn<String> tur = GeneratedColumn<String>(
    'tur',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _egzersizMeta = const VerificationMeta(
    'egzersiz',
  );
  @override
  late final GeneratedColumn<String> egzersiz = GeneratedColumn<String>(
    'egzersiz',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sonucMeta = const VerificationMeta('sonuc');
  @override
  late final GeneratedColumn<String> sonuc = GeneratedColumn<String>(
    'sonuc',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fsrsNotuMeta = const VerificationMeta(
    'fsrsNotu',
  );
  @override
  late final GeneratedColumn<String> fsrsNotu = GeneratedColumn<String>(
    'fsrs_notu',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fsrsSurumuMeta = const VerificationMeta(
    'fsrsSurumu',
  );
  @override
  late final GeneratedColumn<String> fsrsSurumu = GeneratedColumn<String>(
    'fsrs_surumu',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    olayId,
    cihazId,
    cihazSira,
    cihazZamani,
    yerelGun,
    sunucuZamani,
    kelimeId,
    kaynak,
    tur,
    egzersiz,
    sonuc,
    fsrsNotu,
    fsrsSurumu,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tekrar_olaylari';
  @override
  VerificationContext validateIntegrity(
    Insertable<TekrarOlayiRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('olay_id')) {
      context.handle(
        _olayIdMeta,
        olayId.isAcceptableOrUnknown(data['olay_id']!, _olayIdMeta),
      );
    } else if (isInserting) {
      context.missing(_olayIdMeta);
    }
    if (data.containsKey('cihaz_id')) {
      context.handle(
        _cihazIdMeta,
        cihazId.isAcceptableOrUnknown(data['cihaz_id']!, _cihazIdMeta),
      );
    } else if (isInserting) {
      context.missing(_cihazIdMeta);
    }
    if (data.containsKey('cihaz_sira')) {
      context.handle(
        _cihazSiraMeta,
        cihazSira.isAcceptableOrUnknown(data['cihaz_sira']!, _cihazSiraMeta),
      );
    } else if (isInserting) {
      context.missing(_cihazSiraMeta);
    }
    if (data.containsKey('cihaz_zamani')) {
      context.handle(
        _cihazZamaniMeta,
        cihazZamani.isAcceptableOrUnknown(
          data['cihaz_zamani']!,
          _cihazZamaniMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_cihazZamaniMeta);
    }
    if (data.containsKey('yerel_gun')) {
      context.handle(
        _yerelGunMeta,
        yerelGun.isAcceptableOrUnknown(data['yerel_gun']!, _yerelGunMeta),
      );
    } else if (isInserting) {
      context.missing(_yerelGunMeta);
    }
    if (data.containsKey('sunucu_zamani')) {
      context.handle(
        _sunucuZamaniMeta,
        sunucuZamani.isAcceptableOrUnknown(
          data['sunucu_zamani']!,
          _sunucuZamaniMeta,
        ),
      );
    }
    if (data.containsKey('kelime_id')) {
      context.handle(
        _kelimeIdMeta,
        kelimeId.isAcceptableOrUnknown(data['kelime_id']!, _kelimeIdMeta),
      );
    }
    if (data.containsKey('kaynak')) {
      context.handle(
        _kaynakMeta,
        kaynak.isAcceptableOrUnknown(data['kaynak']!, _kaynakMeta),
      );
    }
    if (data.containsKey('tur')) {
      context.handle(
        _turMeta,
        tur.isAcceptableOrUnknown(data['tur']!, _turMeta),
      );
    } else if (isInserting) {
      context.missing(_turMeta);
    }
    if (data.containsKey('egzersiz')) {
      context.handle(
        _egzersizMeta,
        egzersiz.isAcceptableOrUnknown(data['egzersiz']!, _egzersizMeta),
      );
    }
    if (data.containsKey('sonuc')) {
      context.handle(
        _sonucMeta,
        sonuc.isAcceptableOrUnknown(data['sonuc']!, _sonucMeta),
      );
    }
    if (data.containsKey('fsrs_notu')) {
      context.handle(
        _fsrsNotuMeta,
        fsrsNotu.isAcceptableOrUnknown(data['fsrs_notu']!, _fsrsNotuMeta),
      );
    }
    if (data.containsKey('fsrs_surumu')) {
      context.handle(
        _fsrsSurumuMeta,
        fsrsSurumu.isAcceptableOrUnknown(data['fsrs_surumu']!, _fsrsSurumuMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {olayId};
  @override
  TekrarOlayiRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TekrarOlayiRow(
      olayId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}olay_id'],
      )!,
      cihazId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cihaz_id'],
      )!,
      cihazSira: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cihaz_sira'],
      )!,
      cihazZamani: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cihaz_zamani'],
      )!,
      yerelGun: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}yerel_gun'],
      )!,
      sunucuZamani: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sunucu_zamani'],
      ),
      kelimeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kelime_id'],
      ),
      kaynak: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kaynak'],
      ),
      tur: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tur'],
      )!,
      egzersiz: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}egzersiz'],
      ),
      sonuc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sonuc'],
      ),
      fsrsNotu: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fsrs_notu'],
      ),
      fsrsSurumu: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fsrs_surumu'],
      ),
    );
  }

  @override
  $TekrarOlaylariTable createAlias(String alias) {
    return $TekrarOlaylariTable(attachedDatabase, alias);
  }
}

class TekrarOlayiRow extends DataClass implements Insertable<TekrarOlayiRow> {
  final String olayId;
  final String cihazId;
  final int cihazSira;
  final int cihazZamani;
  final String yerelGun;
  final int? sunucuZamani;
  final String? kelimeId;
  final String? kaynak;
  final String tur;
  final String? egzersiz;
  final String? sonuc;
  final String? fsrsNotu;
  final String? fsrsSurumu;
  const TekrarOlayiRow({
    required this.olayId,
    required this.cihazId,
    required this.cihazSira,
    required this.cihazZamani,
    required this.yerelGun,
    this.sunucuZamani,
    this.kelimeId,
    this.kaynak,
    required this.tur,
    this.egzersiz,
    this.sonuc,
    this.fsrsNotu,
    this.fsrsSurumu,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['olay_id'] = Variable<String>(olayId);
    map['cihaz_id'] = Variable<String>(cihazId);
    map['cihaz_sira'] = Variable<int>(cihazSira);
    map['cihaz_zamani'] = Variable<int>(cihazZamani);
    map['yerel_gun'] = Variable<String>(yerelGun);
    if (!nullToAbsent || sunucuZamani != null) {
      map['sunucu_zamani'] = Variable<int>(sunucuZamani);
    }
    if (!nullToAbsent || kelimeId != null) {
      map['kelime_id'] = Variable<String>(kelimeId);
    }
    if (!nullToAbsent || kaynak != null) {
      map['kaynak'] = Variable<String>(kaynak);
    }
    map['tur'] = Variable<String>(tur);
    if (!nullToAbsent || egzersiz != null) {
      map['egzersiz'] = Variable<String>(egzersiz);
    }
    if (!nullToAbsent || sonuc != null) {
      map['sonuc'] = Variable<String>(sonuc);
    }
    if (!nullToAbsent || fsrsNotu != null) {
      map['fsrs_notu'] = Variable<String>(fsrsNotu);
    }
    if (!nullToAbsent || fsrsSurumu != null) {
      map['fsrs_surumu'] = Variable<String>(fsrsSurumu);
    }
    return map;
  }

  TekrarOlaylariCompanion toCompanion(bool nullToAbsent) {
    return TekrarOlaylariCompanion(
      olayId: Value(olayId),
      cihazId: Value(cihazId),
      cihazSira: Value(cihazSira),
      cihazZamani: Value(cihazZamani),
      yerelGun: Value(yerelGun),
      sunucuZamani: sunucuZamani == null && nullToAbsent
          ? const Value.absent()
          : Value(sunucuZamani),
      kelimeId: kelimeId == null && nullToAbsent
          ? const Value.absent()
          : Value(kelimeId),
      kaynak: kaynak == null && nullToAbsent
          ? const Value.absent()
          : Value(kaynak),
      tur: Value(tur),
      egzersiz: egzersiz == null && nullToAbsent
          ? const Value.absent()
          : Value(egzersiz),
      sonuc: sonuc == null && nullToAbsent
          ? const Value.absent()
          : Value(sonuc),
      fsrsNotu: fsrsNotu == null && nullToAbsent
          ? const Value.absent()
          : Value(fsrsNotu),
      fsrsSurumu: fsrsSurumu == null && nullToAbsent
          ? const Value.absent()
          : Value(fsrsSurumu),
    );
  }

  factory TekrarOlayiRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TekrarOlayiRow(
      olayId: serializer.fromJson<String>(json['olayId']),
      cihazId: serializer.fromJson<String>(json['cihazId']),
      cihazSira: serializer.fromJson<int>(json['cihazSira']),
      cihazZamani: serializer.fromJson<int>(json['cihazZamani']),
      yerelGun: serializer.fromJson<String>(json['yerelGun']),
      sunucuZamani: serializer.fromJson<int?>(json['sunucuZamani']),
      kelimeId: serializer.fromJson<String?>(json['kelimeId']),
      kaynak: serializer.fromJson<String?>(json['kaynak']),
      tur: serializer.fromJson<String>(json['tur']),
      egzersiz: serializer.fromJson<String?>(json['egzersiz']),
      sonuc: serializer.fromJson<String?>(json['sonuc']),
      fsrsNotu: serializer.fromJson<String?>(json['fsrsNotu']),
      fsrsSurumu: serializer.fromJson<String?>(json['fsrsSurumu']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'olayId': serializer.toJson<String>(olayId),
      'cihazId': serializer.toJson<String>(cihazId),
      'cihazSira': serializer.toJson<int>(cihazSira),
      'cihazZamani': serializer.toJson<int>(cihazZamani),
      'yerelGun': serializer.toJson<String>(yerelGun),
      'sunucuZamani': serializer.toJson<int?>(sunucuZamani),
      'kelimeId': serializer.toJson<String?>(kelimeId),
      'kaynak': serializer.toJson<String?>(kaynak),
      'tur': serializer.toJson<String>(tur),
      'egzersiz': serializer.toJson<String?>(egzersiz),
      'sonuc': serializer.toJson<String?>(sonuc),
      'fsrsNotu': serializer.toJson<String?>(fsrsNotu),
      'fsrsSurumu': serializer.toJson<String?>(fsrsSurumu),
    };
  }

  TekrarOlayiRow copyWith({
    String? olayId,
    String? cihazId,
    int? cihazSira,
    int? cihazZamani,
    String? yerelGun,
    Value<int?> sunucuZamani = const Value.absent(),
    Value<String?> kelimeId = const Value.absent(),
    Value<String?> kaynak = const Value.absent(),
    String? tur,
    Value<String?> egzersiz = const Value.absent(),
    Value<String?> sonuc = const Value.absent(),
    Value<String?> fsrsNotu = const Value.absent(),
    Value<String?> fsrsSurumu = const Value.absent(),
  }) => TekrarOlayiRow(
    olayId: olayId ?? this.olayId,
    cihazId: cihazId ?? this.cihazId,
    cihazSira: cihazSira ?? this.cihazSira,
    cihazZamani: cihazZamani ?? this.cihazZamani,
    yerelGun: yerelGun ?? this.yerelGun,
    sunucuZamani: sunucuZamani.present ? sunucuZamani.value : this.sunucuZamani,
    kelimeId: kelimeId.present ? kelimeId.value : this.kelimeId,
    kaynak: kaynak.present ? kaynak.value : this.kaynak,
    tur: tur ?? this.tur,
    egzersiz: egzersiz.present ? egzersiz.value : this.egzersiz,
    sonuc: sonuc.present ? sonuc.value : this.sonuc,
    fsrsNotu: fsrsNotu.present ? fsrsNotu.value : this.fsrsNotu,
    fsrsSurumu: fsrsSurumu.present ? fsrsSurumu.value : this.fsrsSurumu,
  );
  TekrarOlayiRow copyWithCompanion(TekrarOlaylariCompanion data) {
    return TekrarOlayiRow(
      olayId: data.olayId.present ? data.olayId.value : this.olayId,
      cihazId: data.cihazId.present ? data.cihazId.value : this.cihazId,
      cihazSira: data.cihazSira.present ? data.cihazSira.value : this.cihazSira,
      cihazZamani: data.cihazZamani.present
          ? data.cihazZamani.value
          : this.cihazZamani,
      yerelGun: data.yerelGun.present ? data.yerelGun.value : this.yerelGun,
      sunucuZamani: data.sunucuZamani.present
          ? data.sunucuZamani.value
          : this.sunucuZamani,
      kelimeId: data.kelimeId.present ? data.kelimeId.value : this.kelimeId,
      kaynak: data.kaynak.present ? data.kaynak.value : this.kaynak,
      tur: data.tur.present ? data.tur.value : this.tur,
      egzersiz: data.egzersiz.present ? data.egzersiz.value : this.egzersiz,
      sonuc: data.sonuc.present ? data.sonuc.value : this.sonuc,
      fsrsNotu: data.fsrsNotu.present ? data.fsrsNotu.value : this.fsrsNotu,
      fsrsSurumu: data.fsrsSurumu.present
          ? data.fsrsSurumu.value
          : this.fsrsSurumu,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TekrarOlayiRow(')
          ..write('olayId: $olayId, ')
          ..write('cihazId: $cihazId, ')
          ..write('cihazSira: $cihazSira, ')
          ..write('cihazZamani: $cihazZamani, ')
          ..write('yerelGun: $yerelGun, ')
          ..write('sunucuZamani: $sunucuZamani, ')
          ..write('kelimeId: $kelimeId, ')
          ..write('kaynak: $kaynak, ')
          ..write('tur: $tur, ')
          ..write('egzersiz: $egzersiz, ')
          ..write('sonuc: $sonuc, ')
          ..write('fsrsNotu: $fsrsNotu, ')
          ..write('fsrsSurumu: $fsrsSurumu')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    olayId,
    cihazId,
    cihazSira,
    cihazZamani,
    yerelGun,
    sunucuZamani,
    kelimeId,
    kaynak,
    tur,
    egzersiz,
    sonuc,
    fsrsNotu,
    fsrsSurumu,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TekrarOlayiRow &&
          other.olayId == this.olayId &&
          other.cihazId == this.cihazId &&
          other.cihazSira == this.cihazSira &&
          other.cihazZamani == this.cihazZamani &&
          other.yerelGun == this.yerelGun &&
          other.sunucuZamani == this.sunucuZamani &&
          other.kelimeId == this.kelimeId &&
          other.kaynak == this.kaynak &&
          other.tur == this.tur &&
          other.egzersiz == this.egzersiz &&
          other.sonuc == this.sonuc &&
          other.fsrsNotu == this.fsrsNotu &&
          other.fsrsSurumu == this.fsrsSurumu);
}

class TekrarOlaylariCompanion extends UpdateCompanion<TekrarOlayiRow> {
  final Value<String> olayId;
  final Value<String> cihazId;
  final Value<int> cihazSira;
  final Value<int> cihazZamani;
  final Value<String> yerelGun;
  final Value<int?> sunucuZamani;
  final Value<String?> kelimeId;
  final Value<String?> kaynak;
  final Value<String> tur;
  final Value<String?> egzersiz;
  final Value<String?> sonuc;
  final Value<String?> fsrsNotu;
  final Value<String?> fsrsSurumu;
  final Value<int> rowid;
  const TekrarOlaylariCompanion({
    this.olayId = const Value.absent(),
    this.cihazId = const Value.absent(),
    this.cihazSira = const Value.absent(),
    this.cihazZamani = const Value.absent(),
    this.yerelGun = const Value.absent(),
    this.sunucuZamani = const Value.absent(),
    this.kelimeId = const Value.absent(),
    this.kaynak = const Value.absent(),
    this.tur = const Value.absent(),
    this.egzersiz = const Value.absent(),
    this.sonuc = const Value.absent(),
    this.fsrsNotu = const Value.absent(),
    this.fsrsSurumu = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TekrarOlaylariCompanion.insert({
    required String olayId,
    required String cihazId,
    required int cihazSira,
    required int cihazZamani,
    required String yerelGun,
    this.sunucuZamani = const Value.absent(),
    this.kelimeId = const Value.absent(),
    this.kaynak = const Value.absent(),
    required String tur,
    this.egzersiz = const Value.absent(),
    this.sonuc = const Value.absent(),
    this.fsrsNotu = const Value.absent(),
    this.fsrsSurumu = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : olayId = Value(olayId),
       cihazId = Value(cihazId),
       cihazSira = Value(cihazSira),
       cihazZamani = Value(cihazZamani),
       yerelGun = Value(yerelGun),
       tur = Value(tur);
  static Insertable<TekrarOlayiRow> custom({
    Expression<String>? olayId,
    Expression<String>? cihazId,
    Expression<int>? cihazSira,
    Expression<int>? cihazZamani,
    Expression<String>? yerelGun,
    Expression<int>? sunucuZamani,
    Expression<String>? kelimeId,
    Expression<String>? kaynak,
    Expression<String>? tur,
    Expression<String>? egzersiz,
    Expression<String>? sonuc,
    Expression<String>? fsrsNotu,
    Expression<String>? fsrsSurumu,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (olayId != null) 'olay_id': olayId,
      if (cihazId != null) 'cihaz_id': cihazId,
      if (cihazSira != null) 'cihaz_sira': cihazSira,
      if (cihazZamani != null) 'cihaz_zamani': cihazZamani,
      if (yerelGun != null) 'yerel_gun': yerelGun,
      if (sunucuZamani != null) 'sunucu_zamani': sunucuZamani,
      if (kelimeId != null) 'kelime_id': kelimeId,
      if (kaynak != null) 'kaynak': kaynak,
      if (tur != null) 'tur': tur,
      if (egzersiz != null) 'egzersiz': egzersiz,
      if (sonuc != null) 'sonuc': sonuc,
      if (fsrsNotu != null) 'fsrs_notu': fsrsNotu,
      if (fsrsSurumu != null) 'fsrs_surumu': fsrsSurumu,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TekrarOlaylariCompanion copyWith({
    Value<String>? olayId,
    Value<String>? cihazId,
    Value<int>? cihazSira,
    Value<int>? cihazZamani,
    Value<String>? yerelGun,
    Value<int?>? sunucuZamani,
    Value<String?>? kelimeId,
    Value<String?>? kaynak,
    Value<String>? tur,
    Value<String?>? egzersiz,
    Value<String?>? sonuc,
    Value<String?>? fsrsNotu,
    Value<String?>? fsrsSurumu,
    Value<int>? rowid,
  }) {
    return TekrarOlaylariCompanion(
      olayId: olayId ?? this.olayId,
      cihazId: cihazId ?? this.cihazId,
      cihazSira: cihazSira ?? this.cihazSira,
      cihazZamani: cihazZamani ?? this.cihazZamani,
      yerelGun: yerelGun ?? this.yerelGun,
      sunucuZamani: sunucuZamani ?? this.sunucuZamani,
      kelimeId: kelimeId ?? this.kelimeId,
      kaynak: kaynak ?? this.kaynak,
      tur: tur ?? this.tur,
      egzersiz: egzersiz ?? this.egzersiz,
      sonuc: sonuc ?? this.sonuc,
      fsrsNotu: fsrsNotu ?? this.fsrsNotu,
      fsrsSurumu: fsrsSurumu ?? this.fsrsSurumu,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (olayId.present) {
      map['olay_id'] = Variable<String>(olayId.value);
    }
    if (cihazId.present) {
      map['cihaz_id'] = Variable<String>(cihazId.value);
    }
    if (cihazSira.present) {
      map['cihaz_sira'] = Variable<int>(cihazSira.value);
    }
    if (cihazZamani.present) {
      map['cihaz_zamani'] = Variable<int>(cihazZamani.value);
    }
    if (yerelGun.present) {
      map['yerel_gun'] = Variable<String>(yerelGun.value);
    }
    if (sunucuZamani.present) {
      map['sunucu_zamani'] = Variable<int>(sunucuZamani.value);
    }
    if (kelimeId.present) {
      map['kelime_id'] = Variable<String>(kelimeId.value);
    }
    if (kaynak.present) {
      map['kaynak'] = Variable<String>(kaynak.value);
    }
    if (tur.present) {
      map['tur'] = Variable<String>(tur.value);
    }
    if (egzersiz.present) {
      map['egzersiz'] = Variable<String>(egzersiz.value);
    }
    if (sonuc.present) {
      map['sonuc'] = Variable<String>(sonuc.value);
    }
    if (fsrsNotu.present) {
      map['fsrs_notu'] = Variable<String>(fsrsNotu.value);
    }
    if (fsrsSurumu.present) {
      map['fsrs_surumu'] = Variable<String>(fsrsSurumu.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TekrarOlaylariCompanion(')
          ..write('olayId: $olayId, ')
          ..write('cihazId: $cihazId, ')
          ..write('cihazSira: $cihazSira, ')
          ..write('cihazZamani: $cihazZamani, ')
          ..write('yerelGun: $yerelGun, ')
          ..write('sunucuZamani: $sunucuZamani, ')
          ..write('kelimeId: $kelimeId, ')
          ..write('kaynak: $kaynak, ')
          ..write('tur: $tur, ')
          ..write('egzersiz: $egzersiz, ')
          ..write('sonuc: $sonuc, ')
          ..write('fsrsNotu: $fsrsNotu, ')
          ..write('fsrsSurumu: $fsrsSurumu, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncQueueTable extends SyncQueue
    with TableInfo<$SyncQueueTable, SyncQueueRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _olayIdMeta = const VerificationMeta('olayId');
  @override
  late final GeneratedColumn<String> olayId = GeneratedColumn<String>(
    'olay_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _denemeSayisiMeta = const VerificationMeta(
    'denemeSayisi',
  );
  @override
  late final GeneratedColumn<int> denemeSayisi = GeneratedColumn<int>(
    'deneme_sayisi',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sonDenemeMeta = const VerificationMeta(
    'sonDeneme',
  );
  @override
  late final GeneratedColumn<int> sonDeneme = GeneratedColumn<int>(
    'son_deneme',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durumMeta = const VerificationMeta('durum');
  @override
  late final GeneratedColumn<String> durum = GeneratedColumn<String>(
    'durum',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('bekliyor'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    olayId,
    denemeSayisi,
    sonDeneme,
    durum,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_queue';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncQueueRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('olay_id')) {
      context.handle(
        _olayIdMeta,
        olayId.isAcceptableOrUnknown(data['olay_id']!, _olayIdMeta),
      );
    } else if (isInserting) {
      context.missing(_olayIdMeta);
    }
    if (data.containsKey('deneme_sayisi')) {
      context.handle(
        _denemeSayisiMeta,
        denemeSayisi.isAcceptableOrUnknown(
          data['deneme_sayisi']!,
          _denemeSayisiMeta,
        ),
      );
    }
    if (data.containsKey('son_deneme')) {
      context.handle(
        _sonDenemeMeta,
        sonDeneme.isAcceptableOrUnknown(data['son_deneme']!, _sonDenemeMeta),
      );
    }
    if (data.containsKey('durum')) {
      context.handle(
        _durumMeta,
        durum.isAcceptableOrUnknown(data['durum']!, _durumMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {olayId};
  @override
  SyncQueueRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncQueueRow(
      olayId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}olay_id'],
      )!,
      denemeSayisi: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deneme_sayisi'],
      )!,
      sonDeneme: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}son_deneme'],
      ),
      durum: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}durum'],
      )!,
    );
  }

  @override
  $SyncQueueTable createAlias(String alias) {
    return $SyncQueueTable(attachedDatabase, alias);
  }
}

class SyncQueueRow extends DataClass implements Insertable<SyncQueueRow> {
  final String olayId;
  final int denemeSayisi;
  final int? sonDeneme;
  final String durum;
  const SyncQueueRow({
    required this.olayId,
    required this.denemeSayisi,
    this.sonDeneme,
    required this.durum,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['olay_id'] = Variable<String>(olayId);
    map['deneme_sayisi'] = Variable<int>(denemeSayisi);
    if (!nullToAbsent || sonDeneme != null) {
      map['son_deneme'] = Variable<int>(sonDeneme);
    }
    map['durum'] = Variable<String>(durum);
    return map;
  }

  SyncQueueCompanion toCompanion(bool nullToAbsent) {
    return SyncQueueCompanion(
      olayId: Value(olayId),
      denemeSayisi: Value(denemeSayisi),
      sonDeneme: sonDeneme == null && nullToAbsent
          ? const Value.absent()
          : Value(sonDeneme),
      durum: Value(durum),
    );
  }

  factory SyncQueueRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncQueueRow(
      olayId: serializer.fromJson<String>(json['olayId']),
      denemeSayisi: serializer.fromJson<int>(json['denemeSayisi']),
      sonDeneme: serializer.fromJson<int?>(json['sonDeneme']),
      durum: serializer.fromJson<String>(json['durum']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'olayId': serializer.toJson<String>(olayId),
      'denemeSayisi': serializer.toJson<int>(denemeSayisi),
      'sonDeneme': serializer.toJson<int?>(sonDeneme),
      'durum': serializer.toJson<String>(durum),
    };
  }

  SyncQueueRow copyWith({
    String? olayId,
    int? denemeSayisi,
    Value<int?> sonDeneme = const Value.absent(),
    String? durum,
  }) => SyncQueueRow(
    olayId: olayId ?? this.olayId,
    denemeSayisi: denemeSayisi ?? this.denemeSayisi,
    sonDeneme: sonDeneme.present ? sonDeneme.value : this.sonDeneme,
    durum: durum ?? this.durum,
  );
  SyncQueueRow copyWithCompanion(SyncQueueCompanion data) {
    return SyncQueueRow(
      olayId: data.olayId.present ? data.olayId.value : this.olayId,
      denemeSayisi: data.denemeSayisi.present
          ? data.denemeSayisi.value
          : this.denemeSayisi,
      sonDeneme: data.sonDeneme.present ? data.sonDeneme.value : this.sonDeneme,
      durum: data.durum.present ? data.durum.value : this.durum,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueRow(')
          ..write('olayId: $olayId, ')
          ..write('denemeSayisi: $denemeSayisi, ')
          ..write('sonDeneme: $sonDeneme, ')
          ..write('durum: $durum')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(olayId, denemeSayisi, sonDeneme, durum);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncQueueRow &&
          other.olayId == this.olayId &&
          other.denemeSayisi == this.denemeSayisi &&
          other.sonDeneme == this.sonDeneme &&
          other.durum == this.durum);
}

class SyncQueueCompanion extends UpdateCompanion<SyncQueueRow> {
  final Value<String> olayId;
  final Value<int> denemeSayisi;
  final Value<int?> sonDeneme;
  final Value<String> durum;
  final Value<int> rowid;
  const SyncQueueCompanion({
    this.olayId = const Value.absent(),
    this.denemeSayisi = const Value.absent(),
    this.sonDeneme = const Value.absent(),
    this.durum = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncQueueCompanion.insert({
    required String olayId,
    this.denemeSayisi = const Value.absent(),
    this.sonDeneme = const Value.absent(),
    this.durum = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : olayId = Value(olayId);
  static Insertable<SyncQueueRow> custom({
    Expression<String>? olayId,
    Expression<int>? denemeSayisi,
    Expression<int>? sonDeneme,
    Expression<String>? durum,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (olayId != null) 'olay_id': olayId,
      if (denemeSayisi != null) 'deneme_sayisi': denemeSayisi,
      if (sonDeneme != null) 'son_deneme': sonDeneme,
      if (durum != null) 'durum': durum,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncQueueCompanion copyWith({
    Value<String>? olayId,
    Value<int>? denemeSayisi,
    Value<int?>? sonDeneme,
    Value<String>? durum,
    Value<int>? rowid,
  }) {
    return SyncQueueCompanion(
      olayId: olayId ?? this.olayId,
      denemeSayisi: denemeSayisi ?? this.denemeSayisi,
      sonDeneme: sonDeneme ?? this.sonDeneme,
      durum: durum ?? this.durum,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (olayId.present) {
      map['olay_id'] = Variable<String>(olayId.value);
    }
    if (denemeSayisi.present) {
      map['deneme_sayisi'] = Variable<int>(denemeSayisi.value);
    }
    if (sonDeneme.present) {
      map['son_deneme'] = Variable<int>(sonDeneme.value);
    }
    if (durum.present) {
      map['durum'] = Variable<String>(durum.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueCompanion(')
          ..write('olayId: $olayId, ')
          ..write('denemeSayisi: $denemeSayisi, ')
          ..write('sonDeneme: $sonDeneme, ')
          ..write('durum: $durum, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _anahtarMeta = const VerificationMeta(
    'anahtar',
  );
  @override
  late final GeneratedColumn<String> anahtar = GeneratedColumn<String>(
    'anahtar',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _degerMeta = const VerificationMeta('deger');
  @override
  late final GeneratedColumn<String> deger = GeneratedColumn<String>(
    'deger',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _guncellemeZamaniMeta = const VerificationMeta(
    'guncellemeZamani',
  );
  @override
  late final GeneratedColumn<int> guncellemeZamani = GeneratedColumn<int>(
    'guncelleme_zamani',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [anahtar, deger, guncellemeZamani];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('anahtar')) {
      context.handle(
        _anahtarMeta,
        anahtar.isAcceptableOrUnknown(data['anahtar']!, _anahtarMeta),
      );
    } else if (isInserting) {
      context.missing(_anahtarMeta);
    }
    if (data.containsKey('deger')) {
      context.handle(
        _degerMeta,
        deger.isAcceptableOrUnknown(data['deger']!, _degerMeta),
      );
    } else if (isInserting) {
      context.missing(_degerMeta);
    }
    if (data.containsKey('guncelleme_zamani')) {
      context.handle(
        _guncellemeZamaniMeta,
        guncellemeZamani.isAcceptableOrUnknown(
          data['guncelleme_zamani']!,
          _guncellemeZamaniMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_guncellemeZamaniMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {anahtar};
  @override
  AppSettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSettingRow(
      anahtar: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}anahtar'],
      )!,
      deger: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deger'],
      )!,
      guncellemeZamani: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}guncelleme_zamani'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSettingRow extends DataClass implements Insertable<AppSettingRow> {
  final String anahtar;
  final String deger;
  final int guncellemeZamani;
  const AppSettingRow({
    required this.anahtar,
    required this.deger,
    required this.guncellemeZamani,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['anahtar'] = Variable<String>(anahtar);
    map['deger'] = Variable<String>(deger);
    map['guncelleme_zamani'] = Variable<int>(guncellemeZamani);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(
      anahtar: Value(anahtar),
      deger: Value(deger),
      guncellemeZamani: Value(guncellemeZamani),
    );
  }

  factory AppSettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSettingRow(
      anahtar: serializer.fromJson<String>(json['anahtar']),
      deger: serializer.fromJson<String>(json['deger']),
      guncellemeZamani: serializer.fromJson<int>(json['guncellemeZamani']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'anahtar': serializer.toJson<String>(anahtar),
      'deger': serializer.toJson<String>(deger),
      'guncellemeZamani': serializer.toJson<int>(guncellemeZamani),
    };
  }

  AppSettingRow copyWith({
    String? anahtar,
    String? deger,
    int? guncellemeZamani,
  }) => AppSettingRow(
    anahtar: anahtar ?? this.anahtar,
    deger: deger ?? this.deger,
    guncellemeZamani: guncellemeZamani ?? this.guncellemeZamani,
  );
  AppSettingRow copyWithCompanion(AppSettingsCompanion data) {
    return AppSettingRow(
      anahtar: data.anahtar.present ? data.anahtar.value : this.anahtar,
      deger: data.deger.present ? data.deger.value : this.deger,
      guncellemeZamani: data.guncellemeZamani.present
          ? data.guncellemeZamani.value
          : this.guncellemeZamani,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingRow(')
          ..write('anahtar: $anahtar, ')
          ..write('deger: $deger, ')
          ..write('guncellemeZamani: $guncellemeZamani')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(anahtar, deger, guncellemeZamani);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingRow &&
          other.anahtar == this.anahtar &&
          other.deger == this.deger &&
          other.guncellemeZamani == this.guncellemeZamani);
}

class AppSettingsCompanion extends UpdateCompanion<AppSettingRow> {
  final Value<String> anahtar;
  final Value<String> deger;
  final Value<int> guncellemeZamani;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.anahtar = const Value.absent(),
    this.deger = const Value.absent(),
    this.guncellemeZamani = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String anahtar,
    required String deger,
    required int guncellemeZamani,
    this.rowid = const Value.absent(),
  }) : anahtar = Value(anahtar),
       deger = Value(deger),
       guncellemeZamani = Value(guncellemeZamani);
  static Insertable<AppSettingRow> custom({
    Expression<String>? anahtar,
    Expression<String>? deger,
    Expression<int>? guncellemeZamani,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (anahtar != null) 'anahtar': anahtar,
      if (deger != null) 'deger': deger,
      if (guncellemeZamani != null) 'guncelleme_zamani': guncellemeZamani,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? anahtar,
    Value<String>? deger,
    Value<int>? guncellemeZamani,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      anahtar: anahtar ?? this.anahtar,
      deger: deger ?? this.deger,
      guncellemeZamani: guncellemeZamani ?? this.guncellemeZamani,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (anahtar.present) {
      map['anahtar'] = Variable<String>(anahtar.value);
    }
    if (deger.present) {
      map['deger'] = Variable<String>(deger.value);
    }
    if (guncellemeZamani.present) {
      map['guncelleme_zamani'] = Variable<int>(guncellemeZamani.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('anahtar: $anahtar, ')
          ..write('deger: $deger, ')
          ..write('guncellemeZamani: $guncellemeZamani, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$UserDatabase extends GeneratedDatabase {
  _$UserDatabase(QueryExecutor e) : super(e);
  $UserDatabaseManager get managers => $UserDatabaseManager(this);
  late final $UserListsTable userLists = $UserListsTable(this);
  late final $UserWordsTable userWords = $UserWordsTable(this);
  late final $WordProgressTable wordProgress = $WordProgressTable(this);
  late final $TekrarOlaylariTable tekrarOlaylari = $TekrarOlaylariTable(this);
  late final $SyncQueueTable syncQueue = $SyncQueueTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    userLists,
    userWords,
    wordProgress,
    tekrarOlaylari,
    syncQueue,
    appSettings,
  ];
}

typedef $$UserListsTableCreateCompanionBuilder = UserListsCompanion Function({
  required String id,
  required String ad,
  required int olusturmaZamani,
  required int guncellemeZamani,
  Value<bool> silindi,
  Value<int> rowid,
});
typedef $$UserListsTableUpdateCompanionBuilder = UserListsCompanion Function({
  Value<String> id,
  Value<String> ad,
  Value<int> olusturmaZamani,
  Value<int> guncellemeZamani,
  Value<bool> silindi,
  Value<int> rowid,
});

class $$UserListsTableFilterComposer
    extends Composer<_$UserDatabase, $UserListsTable> {
  $$UserListsTableFilterComposer({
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

  ColumnFilters<String> get ad => $composableBuilder(
    column: $table.ad,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get olusturmaZamani => $composableBuilder(
    column: $table.olusturmaZamani,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get silindi => $composableBuilder(
    column: $table.silindi,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserListsTableOrderingComposer
    extends Composer<_$UserDatabase, $UserListsTable> {
  $$UserListsTableOrderingComposer({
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

  ColumnOrderings<String> get ad => $composableBuilder(
    column: $table.ad,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get olusturmaZamani => $composableBuilder(
    column: $table.olusturmaZamani,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get silindi => $composableBuilder(
    column: $table.silindi,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserListsTableAnnotationComposer
    extends Composer<_$UserDatabase, $UserListsTable> {
  $$UserListsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get ad =>
      $composableBuilder(column: $table.ad, builder: (column) => column);

  GeneratedColumn<int> get olusturmaZamani => $composableBuilder(
    column: $table.olusturmaZamani,
    builder: (column) => column,
  );

  GeneratedColumn<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get silindi =>
      $composableBuilder(column: $table.silindi, builder: (column) => column);
}

class $$UserListsTableTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          $UserListsTable,
          UserListRow,
          $$UserListsTableFilterComposer,
          $$UserListsTableOrderingComposer,
          $$UserListsTableAnnotationComposer,
          $$UserListsTableCreateCompanionBuilder,
          $$UserListsTableUpdateCompanionBuilder,
          (
            UserListRow,
            BaseReferences<_$UserDatabase, $UserListsTable, UserListRow>,
          ),
          UserListRow,
          PrefetchHooks Function()
        > {
  $$UserListsTableTableManager(_$UserDatabase db, $UserListsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserListsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserListsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserListsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> ad = const Value.absent(),
                Value<int> olusturmaZamani = const Value.absent(),
                Value<int> guncellemeZamani = const Value.absent(),
                Value<bool> silindi = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserListsCompanion(
                id: id,
                ad: ad,
                olusturmaZamani: olusturmaZamani,
                guncellemeZamani: guncellemeZamani,
                silindi: silindi,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String ad,
                required int olusturmaZamani,
                required int guncellemeZamani,
                Value<bool> silindi = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserListsCompanion.insert(
                id: id,
                ad: ad,
                olusturmaZamani: olusturmaZamani,
                guncellemeZamani: guncellemeZamani,
                silindi: silindi,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UserListsTable, UserListRow>(table),
                  BaseReferences<_$UserDatabase, $UserListsTable, UserListRow>(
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

typedef $$UserListsTableProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      $UserListsTable,
      UserListRow,
      $$UserListsTableFilterComposer,
      $$UserListsTableOrderingComposer,
      $$UserListsTableAnnotationComposer,
      $$UserListsTableCreateCompanionBuilder,
      $$UserListsTableUpdateCompanionBuilder,
      (
        UserListRow,
        BaseReferences<_$UserDatabase, $UserListsTable, UserListRow>,
      ),
      UserListRow,
      PrefetchHooks Function()
    >;
typedef $$UserWordsTableCreateCompanionBuilder = UserWordsCompanion Function({
  required String id,
  Value<String?> listeId,
  required String en,
  required String tr,
  Value<String?> ornekEn,
  Value<String?> ornekTr,
  Value<String?> gorselYolu,
  Value<String?> sesYolu,
  Value<String?> sesTuru,
  required int olusturmaZamani,
  required int guncellemeZamani,
  Value<bool> silindi,
  Value<int> rowid,
});
typedef $$UserWordsTableUpdateCompanionBuilder = UserWordsCompanion Function({
  Value<String> id,
  Value<String?> listeId,
  Value<String> en,
  Value<String> tr,
  Value<String?> ornekEn,
  Value<String?> ornekTr,
  Value<String?> gorselYolu,
  Value<String?> sesYolu,
  Value<String?> sesTuru,
  Value<int> olusturmaZamani,
  Value<int> guncellemeZamani,
  Value<bool> silindi,
  Value<int> rowid,
});

class $$UserWordsTableFilterComposer
    extends Composer<_$UserDatabase, $UserWordsTable> {
  $$UserWordsTableFilterComposer({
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

  ColumnFilters<String> get listeId => $composableBuilder(
    column: $table.listeId,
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

  ColumnFilters<String> get ornekEn => $composableBuilder(
    column: $table.ornekEn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ornekTr => $composableBuilder(
    column: $table.ornekTr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get gorselYolu => $composableBuilder(
    column: $table.gorselYolu,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sesYolu => $composableBuilder(
    column: $table.sesYolu,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sesTuru => $composableBuilder(
    column: $table.sesTuru,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get olusturmaZamani => $composableBuilder(
    column: $table.olusturmaZamani,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get silindi => $composableBuilder(
    column: $table.silindi,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserWordsTableOrderingComposer
    extends Composer<_$UserDatabase, $UserWordsTable> {
  $$UserWordsTableOrderingComposer({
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

  ColumnOrderings<String> get listeId => $composableBuilder(
    column: $table.listeId,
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

  ColumnOrderings<String> get ornekEn => $composableBuilder(
    column: $table.ornekEn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ornekTr => $composableBuilder(
    column: $table.ornekTr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get gorselYolu => $composableBuilder(
    column: $table.gorselYolu,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sesYolu => $composableBuilder(
    column: $table.sesYolu,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sesTuru => $composableBuilder(
    column: $table.sesTuru,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get olusturmaZamani => $composableBuilder(
    column: $table.olusturmaZamani,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get silindi => $composableBuilder(
    column: $table.silindi,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserWordsTableAnnotationComposer
    extends Composer<_$UserDatabase, $UserWordsTable> {
  $$UserWordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get listeId =>
      $composableBuilder(column: $table.listeId, builder: (column) => column);

  GeneratedColumn<String> get en =>
      $composableBuilder(column: $table.en, builder: (column) => column);

  GeneratedColumn<String> get tr =>
      $composableBuilder(column: $table.tr, builder: (column) => column);

  GeneratedColumn<String> get ornekEn =>
      $composableBuilder(column: $table.ornekEn, builder: (column) => column);

  GeneratedColumn<String> get ornekTr =>
      $composableBuilder(column: $table.ornekTr, builder: (column) => column);

  GeneratedColumn<String> get gorselYolu => $composableBuilder(
    column: $table.gorselYolu,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sesYolu =>
      $composableBuilder(column: $table.sesYolu, builder: (column) => column);

  GeneratedColumn<String> get sesTuru =>
      $composableBuilder(column: $table.sesTuru, builder: (column) => column);

  GeneratedColumn<int> get olusturmaZamani => $composableBuilder(
    column: $table.olusturmaZamani,
    builder: (column) => column,
  );

  GeneratedColumn<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get silindi =>
      $composableBuilder(column: $table.silindi, builder: (column) => column);
}

class $$UserWordsTableTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          $UserWordsTable,
          UserWordRow,
          $$UserWordsTableFilterComposer,
          $$UserWordsTableOrderingComposer,
          $$UserWordsTableAnnotationComposer,
          $$UserWordsTableCreateCompanionBuilder,
          $$UserWordsTableUpdateCompanionBuilder,
          (
            UserWordRow,
            BaseReferences<_$UserDatabase, $UserWordsTable, UserWordRow>,
          ),
          UserWordRow,
          PrefetchHooks Function()
        > {
  $$UserWordsTableTableManager(_$UserDatabase db, $UserWordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserWordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserWordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserWordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> listeId = const Value.absent(),
                Value<String> en = const Value.absent(),
                Value<String> tr = const Value.absent(),
                Value<String?> ornekEn = const Value.absent(),
                Value<String?> ornekTr = const Value.absent(),
                Value<String?> gorselYolu = const Value.absent(),
                Value<String?> sesYolu = const Value.absent(),
                Value<String?> sesTuru = const Value.absent(),
                Value<int> olusturmaZamani = const Value.absent(),
                Value<int> guncellemeZamani = const Value.absent(),
                Value<bool> silindi = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserWordsCompanion(
                id: id,
                listeId: listeId,
                en: en,
                tr: tr,
                ornekEn: ornekEn,
                ornekTr: ornekTr,
                gorselYolu: gorselYolu,
                sesYolu: sesYolu,
                sesTuru: sesTuru,
                olusturmaZamani: olusturmaZamani,
                guncellemeZamani: guncellemeZamani,
                silindi: silindi,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> listeId = const Value.absent(),
                required String en,
                required String tr,
                Value<String?> ornekEn = const Value.absent(),
                Value<String?> ornekTr = const Value.absent(),
                Value<String?> gorselYolu = const Value.absent(),
                Value<String?> sesYolu = const Value.absent(),
                Value<String?> sesTuru = const Value.absent(),
                required int olusturmaZamani,
                required int guncellemeZamani,
                Value<bool> silindi = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserWordsCompanion.insert(
                id: id,
                listeId: listeId,
                en: en,
                tr: tr,
                ornekEn: ornekEn,
                ornekTr: ornekTr,
                gorselYolu: gorselYolu,
                sesYolu: sesYolu,
                sesTuru: sesTuru,
                olusturmaZamani: olusturmaZamani,
                guncellemeZamani: guncellemeZamani,
                silindi: silindi,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UserWordsTable, UserWordRow>(table),
                  BaseReferences<_$UserDatabase, $UserWordsTable, UserWordRow>(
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

typedef $$UserWordsTableProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      $UserWordsTable,
      UserWordRow,
      $$UserWordsTableFilterComposer,
      $$UserWordsTableOrderingComposer,
      $$UserWordsTableAnnotationComposer,
      $$UserWordsTableCreateCompanionBuilder,
      $$UserWordsTableUpdateCompanionBuilder,
      (
        UserWordRow,
        BaseReferences<_$UserDatabase, $UserWordsTable, UserWordRow>,
      ),
      UserWordRow,
      PrefetchHooks Function()
    >;
typedef $$WordProgressTableCreateCompanionBuilder =
    WordProgressCompanion Function({
      required String kelimeId,
      required String kaynak,
      Value<bool> ilkOgrenmeBitti,
      Value<int> dogruSayaci,
      Value<int> yanlisSayisi,
      Value<bool> zor,
      Value<int?> dinlenmeBitis,
      Value<String?> fsrsDurumu,
      Value<int?> siradakiTekrar,
      Value<String?> sonEgzersiz,
      required int guncellemeZamani,
      Value<int> rowid,
    });
typedef $$WordProgressTableUpdateCompanionBuilder =
    WordProgressCompanion Function({
      Value<String> kelimeId,
      Value<String> kaynak,
      Value<bool> ilkOgrenmeBitti,
      Value<int> dogruSayaci,
      Value<int> yanlisSayisi,
      Value<bool> zor,
      Value<int?> dinlenmeBitis,
      Value<String?> fsrsDurumu,
      Value<int?> siradakiTekrar,
      Value<String?> sonEgzersiz,
      Value<int> guncellemeZamani,
      Value<int> rowid,
    });

class $$WordProgressTableFilterComposer
    extends Composer<_$UserDatabase, $WordProgressTable> {
  $$WordProgressTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get kelimeId => $composableBuilder(
    column: $table.kelimeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kaynak => $composableBuilder(
    column: $table.kaynak,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get ilkOgrenmeBitti => $composableBuilder(
    column: $table.ilkOgrenmeBitti,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dogruSayaci => $composableBuilder(
    column: $table.dogruSayaci,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get yanlisSayisi => $composableBuilder(
    column: $table.yanlisSayisi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get zor => $composableBuilder(
    column: $table.zor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dinlenmeBitis => $composableBuilder(
    column: $table.dinlenmeBitis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fsrsDurumu => $composableBuilder(
    column: $table.fsrsDurumu,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get siradakiTekrar => $composableBuilder(
    column: $table.siradakiTekrar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sonEgzersiz => $composableBuilder(
    column: $table.sonEgzersiz,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WordProgressTableOrderingComposer
    extends Composer<_$UserDatabase, $WordProgressTable> {
  $$WordProgressTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kelimeId => $composableBuilder(
    column: $table.kelimeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kaynak => $composableBuilder(
    column: $table.kaynak,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get ilkOgrenmeBitti => $composableBuilder(
    column: $table.ilkOgrenmeBitti,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dogruSayaci => $composableBuilder(
    column: $table.dogruSayaci,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get yanlisSayisi => $composableBuilder(
    column: $table.yanlisSayisi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get zor => $composableBuilder(
    column: $table.zor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dinlenmeBitis => $composableBuilder(
    column: $table.dinlenmeBitis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fsrsDurumu => $composableBuilder(
    column: $table.fsrsDurumu,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get siradakiTekrar => $composableBuilder(
    column: $table.siradakiTekrar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sonEgzersiz => $composableBuilder(
    column: $table.sonEgzersiz,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WordProgressTableAnnotationComposer
    extends Composer<_$UserDatabase, $WordProgressTable> {
  $$WordProgressTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get kelimeId =>
      $composableBuilder(column: $table.kelimeId, builder: (column) => column);

  GeneratedColumn<String> get kaynak =>
      $composableBuilder(column: $table.kaynak, builder: (column) => column);

  GeneratedColumn<bool> get ilkOgrenmeBitti => $composableBuilder(
    column: $table.ilkOgrenmeBitti,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dogruSayaci => $composableBuilder(
    column: $table.dogruSayaci,
    builder: (column) => column,
  );

  GeneratedColumn<int> get yanlisSayisi => $composableBuilder(
    column: $table.yanlisSayisi,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get zor =>
      $composableBuilder(column: $table.zor, builder: (column) => column);

  GeneratedColumn<int> get dinlenmeBitis => $composableBuilder(
    column: $table.dinlenmeBitis,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fsrsDurumu => $composableBuilder(
    column: $table.fsrsDurumu,
    builder: (column) => column,
  );

  GeneratedColumn<int> get siradakiTekrar => $composableBuilder(
    column: $table.siradakiTekrar,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sonEgzersiz => $composableBuilder(
    column: $table.sonEgzersiz,
    builder: (column) => column,
  );

  GeneratedColumn<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => column,
  );
}

class $$WordProgressTableTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          $WordProgressTable,
          WordProgressRow,
          $$WordProgressTableFilterComposer,
          $$WordProgressTableOrderingComposer,
          $$WordProgressTableAnnotationComposer,
          $$WordProgressTableCreateCompanionBuilder,
          $$WordProgressTableUpdateCompanionBuilder,
          (
            WordProgressRow,
            BaseReferences<_$UserDatabase, $WordProgressTable, WordProgressRow>,
          ),
          WordProgressRow,
          PrefetchHooks Function()
        > {
  $$WordProgressTableTableManager(_$UserDatabase db, $WordProgressTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WordProgressTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WordProgressTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WordProgressTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> kelimeId = const Value.absent(),
                Value<String> kaynak = const Value.absent(),
                Value<bool> ilkOgrenmeBitti = const Value.absent(),
                Value<int> dogruSayaci = const Value.absent(),
                Value<int> yanlisSayisi = const Value.absent(),
                Value<bool> zor = const Value.absent(),
                Value<int?> dinlenmeBitis = const Value.absent(),
                Value<String?> fsrsDurumu = const Value.absent(),
                Value<int?> siradakiTekrar = const Value.absent(),
                Value<String?> sonEgzersiz = const Value.absent(),
                Value<int> guncellemeZamani = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WordProgressCompanion(
                kelimeId: kelimeId,
                kaynak: kaynak,
                ilkOgrenmeBitti: ilkOgrenmeBitti,
                dogruSayaci: dogruSayaci,
                yanlisSayisi: yanlisSayisi,
                zor: zor,
                dinlenmeBitis: dinlenmeBitis,
                fsrsDurumu: fsrsDurumu,
                siradakiTekrar: siradakiTekrar,
                sonEgzersiz: sonEgzersiz,
                guncellemeZamani: guncellemeZamani,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String kelimeId,
                required String kaynak,
                Value<bool> ilkOgrenmeBitti = const Value.absent(),
                Value<int> dogruSayaci = const Value.absent(),
                Value<int> yanlisSayisi = const Value.absent(),
                Value<bool> zor = const Value.absent(),
                Value<int?> dinlenmeBitis = const Value.absent(),
                Value<String?> fsrsDurumu = const Value.absent(),
                Value<int?> siradakiTekrar = const Value.absent(),
                Value<String?> sonEgzersiz = const Value.absent(),
                required int guncellemeZamani,
                Value<int> rowid = const Value.absent(),
              }) => WordProgressCompanion.insert(
                kelimeId: kelimeId,
                kaynak: kaynak,
                ilkOgrenmeBitti: ilkOgrenmeBitti,
                dogruSayaci: dogruSayaci,
                yanlisSayisi: yanlisSayisi,
                zor: zor,
                dinlenmeBitis: dinlenmeBitis,
                fsrsDurumu: fsrsDurumu,
                siradakiTekrar: siradakiTekrar,
                sonEgzersiz: sonEgzersiz,
                guncellemeZamani: guncellemeZamani,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WordProgressTable, WordProgressRow>(table),
                  BaseReferences<
                    _$UserDatabase,
                    $WordProgressTable,
                    WordProgressRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WordProgressTableProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      $WordProgressTable,
      WordProgressRow,
      $$WordProgressTableFilterComposer,
      $$WordProgressTableOrderingComposer,
      $$WordProgressTableAnnotationComposer,
      $$WordProgressTableCreateCompanionBuilder,
      $$WordProgressTableUpdateCompanionBuilder,
      (
        WordProgressRow,
        BaseReferences<_$UserDatabase, $WordProgressTable, WordProgressRow>,
      ),
      WordProgressRow,
      PrefetchHooks Function()
    >;
typedef $$TekrarOlaylariTableCreateCompanionBuilder =
    TekrarOlaylariCompanion Function({
      required String olayId,
      required String cihazId,
      required int cihazSira,
      required int cihazZamani,
      required String yerelGun,
      Value<int?> sunucuZamani,
      Value<String?> kelimeId,
      Value<String?> kaynak,
      required String tur,
      Value<String?> egzersiz,
      Value<String?> sonuc,
      Value<String?> fsrsNotu,
      Value<String?> fsrsSurumu,
      Value<int> rowid,
    });
typedef $$TekrarOlaylariTableUpdateCompanionBuilder =
    TekrarOlaylariCompanion Function({
      Value<String> olayId,
      Value<String> cihazId,
      Value<int> cihazSira,
      Value<int> cihazZamani,
      Value<String> yerelGun,
      Value<int?> sunucuZamani,
      Value<String?> kelimeId,
      Value<String?> kaynak,
      Value<String> tur,
      Value<String?> egzersiz,
      Value<String?> sonuc,
      Value<String?> fsrsNotu,
      Value<String?> fsrsSurumu,
      Value<int> rowid,
    });

class $$TekrarOlaylariTableFilterComposer
    extends Composer<_$UserDatabase, $TekrarOlaylariTable> {
  $$TekrarOlaylariTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get olayId => $composableBuilder(
    column: $table.olayId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cihazId => $composableBuilder(
    column: $table.cihazId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cihazSira => $composableBuilder(
    column: $table.cihazSira,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cihazZamani => $composableBuilder(
    column: $table.cihazZamani,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get yerelGun => $composableBuilder(
    column: $table.yerelGun,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sunucuZamani => $composableBuilder(
    column: $table.sunucuZamani,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kelimeId => $composableBuilder(
    column: $table.kelimeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kaynak => $composableBuilder(
    column: $table.kaynak,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tur => $composableBuilder(
    column: $table.tur,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get egzersiz => $composableBuilder(
    column: $table.egzersiz,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sonuc => $composableBuilder(
    column: $table.sonuc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fsrsNotu => $composableBuilder(
    column: $table.fsrsNotu,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fsrsSurumu => $composableBuilder(
    column: $table.fsrsSurumu,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TekrarOlaylariTableOrderingComposer
    extends Composer<_$UserDatabase, $TekrarOlaylariTable> {
  $$TekrarOlaylariTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get olayId => $composableBuilder(
    column: $table.olayId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cihazId => $composableBuilder(
    column: $table.cihazId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cihazSira => $composableBuilder(
    column: $table.cihazSira,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cihazZamani => $composableBuilder(
    column: $table.cihazZamani,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get yerelGun => $composableBuilder(
    column: $table.yerelGun,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sunucuZamani => $composableBuilder(
    column: $table.sunucuZamani,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kelimeId => $composableBuilder(
    column: $table.kelimeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kaynak => $composableBuilder(
    column: $table.kaynak,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tur => $composableBuilder(
    column: $table.tur,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get egzersiz => $composableBuilder(
    column: $table.egzersiz,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sonuc => $composableBuilder(
    column: $table.sonuc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fsrsNotu => $composableBuilder(
    column: $table.fsrsNotu,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fsrsSurumu => $composableBuilder(
    column: $table.fsrsSurumu,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TekrarOlaylariTableAnnotationComposer
    extends Composer<_$UserDatabase, $TekrarOlaylariTable> {
  $$TekrarOlaylariTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get olayId =>
      $composableBuilder(column: $table.olayId, builder: (column) => column);

  GeneratedColumn<String> get cihazId =>
      $composableBuilder(column: $table.cihazId, builder: (column) => column);

  GeneratedColumn<int> get cihazSira =>
      $composableBuilder(column: $table.cihazSira, builder: (column) => column);

  GeneratedColumn<int> get cihazZamani => $composableBuilder(
    column: $table.cihazZamani,
    builder: (column) => column,
  );

  GeneratedColumn<String> get yerelGun =>
      $composableBuilder(column: $table.yerelGun, builder: (column) => column);

  GeneratedColumn<int> get sunucuZamani => $composableBuilder(
    column: $table.sunucuZamani,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kelimeId =>
      $composableBuilder(column: $table.kelimeId, builder: (column) => column);

  GeneratedColumn<String> get kaynak =>
      $composableBuilder(column: $table.kaynak, builder: (column) => column);

  GeneratedColumn<String> get tur =>
      $composableBuilder(column: $table.tur, builder: (column) => column);

  GeneratedColumn<String> get egzersiz =>
      $composableBuilder(column: $table.egzersiz, builder: (column) => column);

  GeneratedColumn<String> get sonuc =>
      $composableBuilder(column: $table.sonuc, builder: (column) => column);

  GeneratedColumn<String> get fsrsNotu =>
      $composableBuilder(column: $table.fsrsNotu, builder: (column) => column);

  GeneratedColumn<String> get fsrsSurumu => $composableBuilder(
    column: $table.fsrsSurumu,
    builder: (column) => column,
  );
}

class $$TekrarOlaylariTableTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          $TekrarOlaylariTable,
          TekrarOlayiRow,
          $$TekrarOlaylariTableFilterComposer,
          $$TekrarOlaylariTableOrderingComposer,
          $$TekrarOlaylariTableAnnotationComposer,
          $$TekrarOlaylariTableCreateCompanionBuilder,
          $$TekrarOlaylariTableUpdateCompanionBuilder,
          (
            TekrarOlayiRow,
            BaseReferences<
              _$UserDatabase,
              $TekrarOlaylariTable,
              TekrarOlayiRow
            >,
          ),
          TekrarOlayiRow,
          PrefetchHooks Function()
        > {
  $$TekrarOlaylariTableTableManager(
    _$UserDatabase db,
    $TekrarOlaylariTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TekrarOlaylariTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TekrarOlaylariTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TekrarOlaylariTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> olayId = const Value.absent(),
                Value<String> cihazId = const Value.absent(),
                Value<int> cihazSira = const Value.absent(),
                Value<int> cihazZamani = const Value.absent(),
                Value<String> yerelGun = const Value.absent(),
                Value<int?> sunucuZamani = const Value.absent(),
                Value<String?> kelimeId = const Value.absent(),
                Value<String?> kaynak = const Value.absent(),
                Value<String> tur = const Value.absent(),
                Value<String?> egzersiz = const Value.absent(),
                Value<String?> sonuc = const Value.absent(),
                Value<String?> fsrsNotu = const Value.absent(),
                Value<String?> fsrsSurumu = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TekrarOlaylariCompanion(
                olayId: olayId,
                cihazId: cihazId,
                cihazSira: cihazSira,
                cihazZamani: cihazZamani,
                yerelGun: yerelGun,
                sunucuZamani: sunucuZamani,
                kelimeId: kelimeId,
                kaynak: kaynak,
                tur: tur,
                egzersiz: egzersiz,
                sonuc: sonuc,
                fsrsNotu: fsrsNotu,
                fsrsSurumu: fsrsSurumu,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String olayId,
                required String cihazId,
                required int cihazSira,
                required int cihazZamani,
                required String yerelGun,
                Value<int?> sunucuZamani = const Value.absent(),
                Value<String?> kelimeId = const Value.absent(),
                Value<String?> kaynak = const Value.absent(),
                required String tur,
                Value<String?> egzersiz = const Value.absent(),
                Value<String?> sonuc = const Value.absent(),
                Value<String?> fsrsNotu = const Value.absent(),
                Value<String?> fsrsSurumu = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TekrarOlaylariCompanion.insert(
                olayId: olayId,
                cihazId: cihazId,
                cihazSira: cihazSira,
                cihazZamani: cihazZamani,
                yerelGun: yerelGun,
                sunucuZamani: sunucuZamani,
                kelimeId: kelimeId,
                kaynak: kaynak,
                tur: tur,
                egzersiz: egzersiz,
                sonuc: sonuc,
                fsrsNotu: fsrsNotu,
                fsrsSurumu: fsrsSurumu,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TekrarOlaylariTable, TekrarOlayiRow>(table),
                  BaseReferences<
                    _$UserDatabase,
                    $TekrarOlaylariTable,
                    TekrarOlayiRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TekrarOlaylariTableProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      $TekrarOlaylariTable,
      TekrarOlayiRow,
      $$TekrarOlaylariTableFilterComposer,
      $$TekrarOlaylariTableOrderingComposer,
      $$TekrarOlaylariTableAnnotationComposer,
      $$TekrarOlaylariTableCreateCompanionBuilder,
      $$TekrarOlaylariTableUpdateCompanionBuilder,
      (
        TekrarOlayiRow,
        BaseReferences<_$UserDatabase, $TekrarOlaylariTable, TekrarOlayiRow>,
      ),
      TekrarOlayiRow,
      PrefetchHooks Function()
    >;
typedef $$SyncQueueTableCreateCompanionBuilder = SyncQueueCompanion Function({
  required String olayId,
  Value<int> denemeSayisi,
  Value<int?> sonDeneme,
  Value<String> durum,
  Value<int> rowid,
});
typedef $$SyncQueueTableUpdateCompanionBuilder = SyncQueueCompanion Function({
  Value<String> olayId,
  Value<int> denemeSayisi,
  Value<int?> sonDeneme,
  Value<String> durum,
  Value<int> rowid,
});

class $$SyncQueueTableFilterComposer
    extends Composer<_$UserDatabase, $SyncQueueTable> {
  $$SyncQueueTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get olayId => $composableBuilder(
    column: $table.olayId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get denemeSayisi => $composableBuilder(
    column: $table.denemeSayisi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sonDeneme => $composableBuilder(
    column: $table.sonDeneme,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get durum => $composableBuilder(
    column: $table.durum,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncQueueTableOrderingComposer
    extends Composer<_$UserDatabase, $SyncQueueTable> {
  $$SyncQueueTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get olayId => $composableBuilder(
    column: $table.olayId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get denemeSayisi => $composableBuilder(
    column: $table.denemeSayisi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sonDeneme => $composableBuilder(
    column: $table.sonDeneme,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get durum => $composableBuilder(
    column: $table.durum,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncQueueTableAnnotationComposer
    extends Composer<_$UserDatabase, $SyncQueueTable> {
  $$SyncQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get olayId =>
      $composableBuilder(column: $table.olayId, builder: (column) => column);

  GeneratedColumn<int> get denemeSayisi => $composableBuilder(
    column: $table.denemeSayisi,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sonDeneme =>
      $composableBuilder(column: $table.sonDeneme, builder: (column) => column);

  GeneratedColumn<String> get durum =>
      $composableBuilder(column: $table.durum, builder: (column) => column);
}

class $$SyncQueueTableTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          $SyncQueueTable,
          SyncQueueRow,
          $$SyncQueueTableFilterComposer,
          $$SyncQueueTableOrderingComposer,
          $$SyncQueueTableAnnotationComposer,
          $$SyncQueueTableCreateCompanionBuilder,
          $$SyncQueueTableUpdateCompanionBuilder,
          (
            SyncQueueRow,
            BaseReferences<_$UserDatabase, $SyncQueueTable, SyncQueueRow>,
          ),
          SyncQueueRow,
          PrefetchHooks Function()
        > {
  $$SyncQueueTableTableManager(_$UserDatabase db, $SyncQueueTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncQueueTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncQueueTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> olayId = const Value.absent(),
                Value<int> denemeSayisi = const Value.absent(),
                Value<int?> sonDeneme = const Value.absent(),
                Value<String> durum = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncQueueCompanion(
                olayId: olayId,
                denemeSayisi: denemeSayisi,
                sonDeneme: sonDeneme,
                durum: durum,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String olayId,
                Value<int> denemeSayisi = const Value.absent(),
                Value<int?> sonDeneme = const Value.absent(),
                Value<String> durum = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncQueueCompanion.insert(
                olayId: olayId,
                denemeSayisi: denemeSayisi,
                sonDeneme: sonDeneme,
                durum: durum,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncQueueTable, SyncQueueRow>(table),
                  BaseReferences<_$UserDatabase, $SyncQueueTable, SyncQueueRow>(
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

typedef $$SyncQueueTableProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      $SyncQueueTable,
      SyncQueueRow,
      $$SyncQueueTableFilterComposer,
      $$SyncQueueTableOrderingComposer,
      $$SyncQueueTableAnnotationComposer,
      $$SyncQueueTableCreateCompanionBuilder,
      $$SyncQueueTableUpdateCompanionBuilder,
      (
        SyncQueueRow,
        BaseReferences<_$UserDatabase, $SyncQueueTable, SyncQueueRow>,
      ),
      SyncQueueRow,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String anahtar,
      required String deger,
      required int guncellemeZamani,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> anahtar,
      Value<String> deger,
      Value<int> guncellemeZamani,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$UserDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get anahtar => $composableBuilder(
    column: $table.anahtar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deger => $composableBuilder(
    column: $table.deger,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$UserDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get anahtar => $composableBuilder(
    column: $table.anahtar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deger => $composableBuilder(
    column: $table.deger,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$UserDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get anahtar =>
      $composableBuilder(column: $table.anahtar, builder: (column) => column);

  GeneratedColumn<String> get deger =>
      $composableBuilder(column: $table.deger, builder: (column) => column);

  GeneratedColumn<int> get guncellemeZamani => $composableBuilder(
    column: $table.guncellemeZamani,
    builder: (column) => column,
  );
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$UserDatabase,
          $AppSettingsTable,
          AppSettingRow,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSettingRow,
            BaseReferences<_$UserDatabase, $AppSettingsTable, AppSettingRow>,
          ),
          AppSettingRow,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$UserDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> anahtar = const Value.absent(),
                Value<String> deger = const Value.absent(),
                Value<int> guncellemeZamani = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion(
                anahtar: anahtar,
                deger: deger,
                guncellemeZamani: guncellemeZamani,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String anahtar,
                required String deger,
                required int guncellemeZamani,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                anahtar: anahtar,
                deger: deger,
                guncellemeZamani: guncellemeZamani,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSettingRow>(table),
                  BaseReferences<
                    _$UserDatabase,
                    $AppSettingsTable,
                    AppSettingRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$UserDatabase,
      $AppSettingsTable,
      AppSettingRow,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSettingRow,
        BaseReferences<_$UserDatabase, $AppSettingsTable, AppSettingRow>,
      ),
      AppSettingRow,
      PrefetchHooks Function()
    >;

class $UserDatabaseManager {
  final _$UserDatabase _db;
  $UserDatabaseManager(this._db);
  $$UserListsTableTableManager get userLists =>
      $$UserListsTableTableManager(_db, _db.userLists);
  $$UserWordsTableTableManager get userWords =>
      $$UserWordsTableTableManager(_db, _db.userWords);
  $$WordProgressTableTableManager get wordProgress =>
      $$WordProgressTableTableManager(_db, _db.wordProgress);
  $$TekrarOlaylariTableTableManager get tekrarOlaylari =>
      $$TekrarOlaylariTableTableManager(_db, _db.tekrarOlaylari);
  $$SyncQueueTableTableManager get syncQueue =>
      $$SyncQueueTableTableManager(_db, _db.syncQueue);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
