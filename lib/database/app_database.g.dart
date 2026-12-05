// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $AccountsTable extends Accounts
    with TableInfo<$AccountsTable, AccountEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('EUR'),
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isCreditMeta = const VerificationMeta(
    'isCredit',
  );
  @override
  late final GeneratedColumn<bool> isCredit = GeneratedColumn<bool>(
    'is_credit',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_credit" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isCashMeta = const VerificationMeta('isCash');
  @override
  late final GeneratedColumn<bool> isCash = GeneratedColumn<bool>(
    'is_cash',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_cash" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isPaymentSystemMeta = const VerificationMeta(
    'isPaymentSystem',
  );
  @override
  late final GeneratedColumn<bool> isPaymentSystem = GeneratedColumn<bool>(
    'is_payment_system',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_payment_system" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isBusinessMeta = const VerificationMeta(
    'isBusiness',
  );
  @override
  late final GeneratedColumn<bool> isBusiness = GeneratedColumn<bool>(
    'is_business',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_business" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _totalCreditAmountMeta = const VerificationMeta(
    'totalCreditAmount',
  );
  @override
  late final GeneratedColumn<double> totalCreditAmount =
      GeneratedColumn<double>(
        'total_credit_amount',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _monthlyPaymentMeta = const VerificationMeta(
    'monthlyPayment',
  );
  @override
  late final GeneratedColumn<double> monthlyPayment = GeneratedColumn<double>(
    'monthly_payment',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _creditStartDateMeta = const VerificationMeta(
    'creditStartDate',
  );
  @override
  late final GeneratedColumn<String> creditStartDate = GeneratedColumn<String>(
    'credit_start_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _orderIndexMeta = const VerificationMeta(
    'orderIndex',
  );
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
    'order_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    isDeleted,
    id,
    name,
    currency,
    icon,
    color,
    isCredit,
    isCash,
    isPaymentSystem,
    isBusiness,
    totalCreditAmount,
    monthlyPayment,
    creditStartDate,
    isArchived,
    orderIndex,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'accounts';
  @override
  VerificationContext validateIntegrity(
    Insertable<AccountEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    if (data.containsKey('is_credit')) {
      context.handle(
        _isCreditMeta,
        isCredit.isAcceptableOrUnknown(data['is_credit']!, _isCreditMeta),
      );
    }
    if (data.containsKey('is_cash')) {
      context.handle(
        _isCashMeta,
        isCash.isAcceptableOrUnknown(data['is_cash']!, _isCashMeta),
      );
    }
    if (data.containsKey('is_payment_system')) {
      context.handle(
        _isPaymentSystemMeta,
        isPaymentSystem.isAcceptableOrUnknown(
          data['is_payment_system']!,
          _isPaymentSystemMeta,
        ),
      );
    }
    if (data.containsKey('is_business')) {
      context.handle(
        _isBusinessMeta,
        isBusiness.isAcceptableOrUnknown(data['is_business']!, _isBusinessMeta),
      );
    }
    if (data.containsKey('total_credit_amount')) {
      context.handle(
        _totalCreditAmountMeta,
        totalCreditAmount.isAcceptableOrUnknown(
          data['total_credit_amount']!,
          _totalCreditAmountMeta,
        ),
      );
    }
    if (data.containsKey('monthly_payment')) {
      context.handle(
        _monthlyPaymentMeta,
        monthlyPayment.isAcceptableOrUnknown(
          data['monthly_payment']!,
          _monthlyPaymentMeta,
        ),
      );
    }
    if (data.containsKey('credit_start_date')) {
      context.handle(
        _creditStartDateMeta,
        creditStartDate.isAcceptableOrUnknown(
          data['credit_start_date']!,
          _creditStartDateMeta,
        ),
      );
    }
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
      );
    }
    if (data.containsKey('order_index')) {
      context.handle(
        _orderIndexMeta,
        orderIndex.isAcceptableOrUnknown(data['order_index']!, _orderIndexMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AccountEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AccountEntry(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color'],
      ),
      isCredit: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_credit'],
      )!,
      isCash: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_cash'],
      )!,
      isPaymentSystem: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_payment_system'],
      )!,
      isBusiness: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_business'],
      )!,
      totalCreditAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}total_credit_amount'],
      ),
      monthlyPayment: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}monthly_payment'],
      ),
      creditStartDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}credit_start_date'],
      ),
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      orderIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order_index'],
      )!,
    );
  }

  @override
  $AccountsTable createAlias(String alias) {
    return $AccountsTable(attachedDatabase, alias);
  }
}

class AccountEntry extends DataClass implements Insertable<AccountEntry> {
  final int updatedAt;
  final bool isDeleted;
  final String id;
  final String name;
  final String currency;
  final String? icon;
  final String? color;
  final bool isCredit;
  final bool isCash;
  final bool isPaymentSystem;
  final bool isBusiness;
  final double? totalCreditAmount;
  final double? monthlyPayment;
  final String? creditStartDate;
  final bool isArchived;
  final int orderIndex;
  const AccountEntry({
    required this.updatedAt,
    required this.isDeleted,
    required this.id,
    required this.name,
    required this.currency,
    this.icon,
    this.color,
    required this.isCredit,
    required this.isCash,
    required this.isPaymentSystem,
    required this.isBusiness,
    this.totalCreditAmount,
    this.monthlyPayment,
    this.creditStartDate,
    required this.isArchived,
    required this.orderIndex,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['currency'] = Variable<String>(currency);
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<String>(color);
    }
    map['is_credit'] = Variable<bool>(isCredit);
    map['is_cash'] = Variable<bool>(isCash);
    map['is_payment_system'] = Variable<bool>(isPaymentSystem);
    map['is_business'] = Variable<bool>(isBusiness);
    if (!nullToAbsent || totalCreditAmount != null) {
      map['total_credit_amount'] = Variable<double>(totalCreditAmount);
    }
    if (!nullToAbsent || monthlyPayment != null) {
      map['monthly_payment'] = Variable<double>(monthlyPayment);
    }
    if (!nullToAbsent || creditStartDate != null) {
      map['credit_start_date'] = Variable<String>(creditStartDate);
    }
    map['is_archived'] = Variable<bool>(isArchived);
    map['order_index'] = Variable<int>(orderIndex);
    return map;
  }

  AccountsCompanion toCompanion(bool nullToAbsent) {
    return AccountsCompanion(
      updatedAt: Value(updatedAt),
      isDeleted: Value(isDeleted),
      id: Value(id),
      name: Value(name),
      currency: Value(currency),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
      isCredit: Value(isCredit),
      isCash: Value(isCash),
      isPaymentSystem: Value(isPaymentSystem),
      isBusiness: Value(isBusiness),
      totalCreditAmount: totalCreditAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(totalCreditAmount),
      monthlyPayment: monthlyPayment == null && nullToAbsent
          ? const Value.absent()
          : Value(monthlyPayment),
      creditStartDate: creditStartDate == null && nullToAbsent
          ? const Value.absent()
          : Value(creditStartDate),
      isArchived: Value(isArchived),
      orderIndex: Value(orderIndex),
    );
  }

  factory AccountEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AccountEntry(
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      currency: serializer.fromJson<String>(json['currency']),
      icon: serializer.fromJson<String?>(json['icon']),
      color: serializer.fromJson<String?>(json['color']),
      isCredit: serializer.fromJson<bool>(json['isCredit']),
      isCash: serializer.fromJson<bool>(json['isCash']),
      isPaymentSystem: serializer.fromJson<bool>(json['isPaymentSystem']),
      isBusiness: serializer.fromJson<bool>(json['isBusiness']),
      totalCreditAmount: serializer.fromJson<double?>(
        json['totalCreditAmount'],
      ),
      monthlyPayment: serializer.fromJson<double?>(json['monthlyPayment']),
      creditStartDate: serializer.fromJson<String?>(json['creditStartDate']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'currency': serializer.toJson<String>(currency),
      'icon': serializer.toJson<String?>(icon),
      'color': serializer.toJson<String?>(color),
      'isCredit': serializer.toJson<bool>(isCredit),
      'isCash': serializer.toJson<bool>(isCash),
      'isPaymentSystem': serializer.toJson<bool>(isPaymentSystem),
      'isBusiness': serializer.toJson<bool>(isBusiness),
      'totalCreditAmount': serializer.toJson<double?>(totalCreditAmount),
      'monthlyPayment': serializer.toJson<double?>(monthlyPayment),
      'creditStartDate': serializer.toJson<String?>(creditStartDate),
      'isArchived': serializer.toJson<bool>(isArchived),
      'orderIndex': serializer.toJson<int>(orderIndex),
    };
  }

  AccountEntry copyWith({
    int? updatedAt,
    bool? isDeleted,
    String? id,
    String? name,
    String? currency,
    Value<String?> icon = const Value.absent(),
    Value<String?> color = const Value.absent(),
    bool? isCredit,
    bool? isCash,
    bool? isPaymentSystem,
    bool? isBusiness,
    Value<double?> totalCreditAmount = const Value.absent(),
    Value<double?> monthlyPayment = const Value.absent(),
    Value<String?> creditStartDate = const Value.absent(),
    bool? isArchived,
    int? orderIndex,
  }) => AccountEntry(
    updatedAt: updatedAt ?? this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    id: id ?? this.id,
    name: name ?? this.name,
    currency: currency ?? this.currency,
    icon: icon.present ? icon.value : this.icon,
    color: color.present ? color.value : this.color,
    isCredit: isCredit ?? this.isCredit,
    isCash: isCash ?? this.isCash,
    isPaymentSystem: isPaymentSystem ?? this.isPaymentSystem,
    isBusiness: isBusiness ?? this.isBusiness,
    totalCreditAmount: totalCreditAmount.present
        ? totalCreditAmount.value
        : this.totalCreditAmount,
    monthlyPayment: monthlyPayment.present
        ? monthlyPayment.value
        : this.monthlyPayment,
    creditStartDate: creditStartDate.present
        ? creditStartDate.value
        : this.creditStartDate,
    isArchived: isArchived ?? this.isArchived,
    orderIndex: orderIndex ?? this.orderIndex,
  );
  AccountEntry copyWithCompanion(AccountsCompanion data) {
    return AccountEntry(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      currency: data.currency.present ? data.currency.value : this.currency,
      icon: data.icon.present ? data.icon.value : this.icon,
      color: data.color.present ? data.color.value : this.color,
      isCredit: data.isCredit.present ? data.isCredit.value : this.isCredit,
      isCash: data.isCash.present ? data.isCash.value : this.isCash,
      isPaymentSystem: data.isPaymentSystem.present
          ? data.isPaymentSystem.value
          : this.isPaymentSystem,
      isBusiness: data.isBusiness.present
          ? data.isBusiness.value
          : this.isBusiness,
      totalCreditAmount: data.totalCreditAmount.present
          ? data.totalCreditAmount.value
          : this.totalCreditAmount,
      monthlyPayment: data.monthlyPayment.present
          ? data.monthlyPayment.value
          : this.monthlyPayment,
      creditStartDate: data.creditStartDate.present
          ? data.creditStartDate.value
          : this.creditStartDate,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      orderIndex: data.orderIndex.present
          ? data.orderIndex.value
          : this.orderIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AccountEntry(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('currency: $currency, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('isCredit: $isCredit, ')
          ..write('isCash: $isCash, ')
          ..write('isPaymentSystem: $isPaymentSystem, ')
          ..write('isBusiness: $isBusiness, ')
          ..write('totalCreditAmount: $totalCreditAmount, ')
          ..write('monthlyPayment: $monthlyPayment, ')
          ..write('creditStartDate: $creditStartDate, ')
          ..write('isArchived: $isArchived, ')
          ..write('orderIndex: $orderIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    isDeleted,
    id,
    name,
    currency,
    icon,
    color,
    isCredit,
    isCash,
    isPaymentSystem,
    isBusiness,
    totalCreditAmount,
    monthlyPayment,
    creditStartDate,
    isArchived,
    orderIndex,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountEntry &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.id == this.id &&
          other.name == this.name &&
          other.currency == this.currency &&
          other.icon == this.icon &&
          other.color == this.color &&
          other.isCredit == this.isCredit &&
          other.isCash == this.isCash &&
          other.isPaymentSystem == this.isPaymentSystem &&
          other.isBusiness == this.isBusiness &&
          other.totalCreditAmount == this.totalCreditAmount &&
          other.monthlyPayment == this.monthlyPayment &&
          other.creditStartDate == this.creditStartDate &&
          other.isArchived == this.isArchived &&
          other.orderIndex == this.orderIndex);
}

class AccountsCompanion extends UpdateCompanion<AccountEntry> {
  final Value<int> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> id;
  final Value<String> name;
  final Value<String> currency;
  final Value<String?> icon;
  final Value<String?> color;
  final Value<bool> isCredit;
  final Value<bool> isCash;
  final Value<bool> isPaymentSystem;
  final Value<bool> isBusiness;
  final Value<double?> totalCreditAmount;
  final Value<double?> monthlyPayment;
  final Value<String?> creditStartDate;
  final Value<bool> isArchived;
  final Value<int> orderIndex;
  final Value<int> rowid;
  const AccountsCompanion({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.currency = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.isCredit = const Value.absent(),
    this.isCash = const Value.absent(),
    this.isPaymentSystem = const Value.absent(),
    this.isBusiness = const Value.absent(),
    this.totalCreditAmount = const Value.absent(),
    this.monthlyPayment = const Value.absent(),
    this.creditStartDate = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AccountsCompanion.insert({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String id,
    required String name,
    this.currency = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.isCredit = const Value.absent(),
    this.isCash = const Value.absent(),
    this.isPaymentSystem = const Value.absent(),
    this.isBusiness = const Value.absent(),
    this.totalCreditAmount = const Value.absent(),
    this.monthlyPayment = const Value.absent(),
    this.creditStartDate = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<AccountEntry> custom({
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? currency,
    Expression<String>? icon,
    Expression<String>? color,
    Expression<bool>? isCredit,
    Expression<bool>? isCash,
    Expression<bool>? isPaymentSystem,
    Expression<bool>? isBusiness,
    Expression<double>? totalCreditAmount,
    Expression<double>? monthlyPayment,
    Expression<String>? creditStartDate,
    Expression<bool>? isArchived,
    Expression<int>? orderIndex,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (currency != null) 'currency': currency,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (isCredit != null) 'is_credit': isCredit,
      if (isCash != null) 'is_cash': isCash,
      if (isPaymentSystem != null) 'is_payment_system': isPaymentSystem,
      if (isBusiness != null) 'is_business': isBusiness,
      if (totalCreditAmount != null) 'total_credit_amount': totalCreditAmount,
      if (monthlyPayment != null) 'monthly_payment': monthlyPayment,
      if (creditStartDate != null) 'credit_start_date': creditStartDate,
      if (isArchived != null) 'is_archived': isArchived,
      if (orderIndex != null) 'order_index': orderIndex,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AccountsCompanion copyWith({
    Value<int>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? id,
    Value<String>? name,
    Value<String>? currency,
    Value<String?>? icon,
    Value<String?>? color,
    Value<bool>? isCredit,
    Value<bool>? isCash,
    Value<bool>? isPaymentSystem,
    Value<bool>? isBusiness,
    Value<double?>? totalCreditAmount,
    Value<double?>? monthlyPayment,
    Value<String?>? creditStartDate,
    Value<bool>? isArchived,
    Value<int>? orderIndex,
    Value<int>? rowid,
  }) {
    return AccountsCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      id: id ?? this.id,
      name: name ?? this.name,
      currency: currency ?? this.currency,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      isCredit: isCredit ?? this.isCredit,
      isCash: isCash ?? this.isCash,
      isPaymentSystem: isPaymentSystem ?? this.isPaymentSystem,
      isBusiness: isBusiness ?? this.isBusiness,
      totalCreditAmount: totalCreditAmount ?? this.totalCreditAmount,
      monthlyPayment: monthlyPayment ?? this.monthlyPayment,
      creditStartDate: creditStartDate ?? this.creditStartDate,
      isArchived: isArchived ?? this.isArchived,
      orderIndex: orderIndex ?? this.orderIndex,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (isCredit.present) {
      map['is_credit'] = Variable<bool>(isCredit.value);
    }
    if (isCash.present) {
      map['is_cash'] = Variable<bool>(isCash.value);
    }
    if (isPaymentSystem.present) {
      map['is_payment_system'] = Variable<bool>(isPaymentSystem.value);
    }
    if (isBusiness.present) {
      map['is_business'] = Variable<bool>(isBusiness.value);
    }
    if (totalCreditAmount.present) {
      map['total_credit_amount'] = Variable<double>(totalCreditAmount.value);
    }
    if (monthlyPayment.present) {
      map['monthly_payment'] = Variable<double>(monthlyPayment.value);
    }
    if (creditStartDate.present) {
      map['credit_start_date'] = Variable<String>(creditStartDate.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountsCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('currency: $currency, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('isCredit: $isCredit, ')
          ..write('isCash: $isCash, ')
          ..write('isPaymentSystem: $isPaymentSystem, ')
          ..write('isBusiness: $isBusiness, ')
          ..write('totalCreditAmount: $totalCreditAmount, ')
          ..write('monthlyPayment: $monthlyPayment, ')
          ..write('creditStartDate: $creditStartDate, ')
          ..write('isArchived: $isArchived, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTable extends Categories
    with TableInfo<$CategoriesTable, CategoryEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isIncomeMeta = const VerificationMeta(
    'isIncome',
  );
  @override
  late final GeneratedColumn<bool> isIncome = GeneratedColumn<bool>(
    'is_income',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_income" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isTransferMeta = const VerificationMeta(
    'isTransfer',
  );
  @override
  late final GeneratedColumn<bool> isTransfer = GeneratedColumn<bool>(
    'is_transfer',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_transfer" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _orderIndexMeta = const VerificationMeta(
    'orderIndex',
  );
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
    'order_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    isDeleted,
    id,
    name,
    icon,
    color,
    isIncome,
    isTransfer,
    orderIndex,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    if (data.containsKey('is_income')) {
      context.handle(
        _isIncomeMeta,
        isIncome.isAcceptableOrUnknown(data['is_income']!, _isIncomeMeta),
      );
    }
    if (data.containsKey('is_transfer')) {
      context.handle(
        _isTransferMeta,
        isTransfer.isAcceptableOrUnknown(data['is_transfer']!, _isTransferMeta),
      );
    }
    if (data.containsKey('order_index')) {
      context.handle(
        _orderIndexMeta,
        orderIndex.isAcceptableOrUnknown(data['order_index']!, _orderIndexMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoryEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryEntry(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color'],
      ),
      isIncome: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_income'],
      )!,
      isTransfer: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_transfer'],
      )!,
      orderIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order_index'],
      )!,
    );
  }

  @override
  $CategoriesTable createAlias(String alias) {
    return $CategoriesTable(attachedDatabase, alias);
  }
}

class CategoryEntry extends DataClass implements Insertable<CategoryEntry> {
  final int updatedAt;
  final bool isDeleted;
  final String id;
  final String name;
  final String? icon;
  final String? color;
  final bool isIncome;
  final bool isTransfer;
  final int orderIndex;
  const CategoryEntry({
    required this.updatedAt,
    required this.isDeleted,
    required this.id,
    required this.name,
    this.icon,
    this.color,
    required this.isIncome,
    required this.isTransfer,
    required this.orderIndex,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<String>(color);
    }
    map['is_income'] = Variable<bool>(isIncome);
    map['is_transfer'] = Variable<bool>(isTransfer);
    map['order_index'] = Variable<int>(orderIndex);
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      updatedAt: Value(updatedAt),
      isDeleted: Value(isDeleted),
      id: Value(id),
      name: Value(name),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
      isIncome: Value(isIncome),
      isTransfer: Value(isTransfer),
      orderIndex: Value(orderIndex),
    );
  }

  factory CategoryEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryEntry(
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      icon: serializer.fromJson<String?>(json['icon']),
      color: serializer.fromJson<String?>(json['color']),
      isIncome: serializer.fromJson<bool>(json['isIncome']),
      isTransfer: serializer.fromJson<bool>(json['isTransfer']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'icon': serializer.toJson<String?>(icon),
      'color': serializer.toJson<String?>(color),
      'isIncome': serializer.toJson<bool>(isIncome),
      'isTransfer': serializer.toJson<bool>(isTransfer),
      'orderIndex': serializer.toJson<int>(orderIndex),
    };
  }

  CategoryEntry copyWith({
    int? updatedAt,
    bool? isDeleted,
    String? id,
    String? name,
    Value<String?> icon = const Value.absent(),
    Value<String?> color = const Value.absent(),
    bool? isIncome,
    bool? isTransfer,
    int? orderIndex,
  }) => CategoryEntry(
    updatedAt: updatedAt ?? this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    id: id ?? this.id,
    name: name ?? this.name,
    icon: icon.present ? icon.value : this.icon,
    color: color.present ? color.value : this.color,
    isIncome: isIncome ?? this.isIncome,
    isTransfer: isTransfer ?? this.isTransfer,
    orderIndex: orderIndex ?? this.orderIndex,
  );
  CategoryEntry copyWithCompanion(CategoriesCompanion data) {
    return CategoryEntry(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      icon: data.icon.present ? data.icon.value : this.icon,
      color: data.color.present ? data.color.value : this.color,
      isIncome: data.isIncome.present ? data.isIncome.value : this.isIncome,
      isTransfer: data.isTransfer.present
          ? data.isTransfer.value
          : this.isTransfer,
      orderIndex: data.orderIndex.present
          ? data.orderIndex.value
          : this.orderIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryEntry(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('isIncome: $isIncome, ')
          ..write('isTransfer: $isTransfer, ')
          ..write('orderIndex: $orderIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    isDeleted,
    id,
    name,
    icon,
    color,
    isIncome,
    isTransfer,
    orderIndex,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryEntry &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.id == this.id &&
          other.name == this.name &&
          other.icon == this.icon &&
          other.color == this.color &&
          other.isIncome == this.isIncome &&
          other.isTransfer == this.isTransfer &&
          other.orderIndex == this.orderIndex);
}

class CategoriesCompanion extends UpdateCompanion<CategoryEntry> {
  final Value<int> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> id;
  final Value<String> name;
  final Value<String?> icon;
  final Value<String?> color;
  final Value<bool> isIncome;
  final Value<bool> isTransfer;
  final Value<int> orderIndex;
  final Value<int> rowid;
  const CategoriesCompanion({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.isIncome = const Value.absent(),
    this.isTransfer = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoriesCompanion.insert({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String id,
    required String name,
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.isIncome = const Value.absent(),
    this.isTransfer = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<CategoryEntry> custom({
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? icon,
    Expression<String>? color,
    Expression<bool>? isIncome,
    Expression<bool>? isTransfer,
    Expression<int>? orderIndex,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (isIncome != null) 'is_income': isIncome,
      if (isTransfer != null) 'is_transfer': isTransfer,
      if (orderIndex != null) 'order_index': orderIndex,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoriesCompanion copyWith({
    Value<int>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? id,
    Value<String>? name,
    Value<String?>? icon,
    Value<String?>? color,
    Value<bool>? isIncome,
    Value<bool>? isTransfer,
    Value<int>? orderIndex,
    Value<int>? rowid,
  }) {
    return CategoriesCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      isIncome: isIncome ?? this.isIncome,
      isTransfer: isTransfer ?? this.isTransfer,
      orderIndex: orderIndex ?? this.orderIndex,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (isIncome.present) {
      map['is_income'] = Variable<bool>(isIncome.value);
    }
    if (isTransfer.present) {
      map['is_transfer'] = Variable<bool>(isTransfer.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('isIncome: $isIncome, ')
          ..write('isTransfer: $isTransfer, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SubcategoriesTable extends Subcategories
    with TableInfo<$SubcategoriesTable, SubcategoryEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SubcategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _orderIndexMeta = const VerificationMeta(
    'orderIndex',
  );
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
    'order_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    isDeleted,
    id,
    categoryId,
    name,
    icon,
    color,
    orderIndex,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'subcategories';
  @override
  VerificationContext validateIntegrity(
    Insertable<SubcategoryEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    if (data.containsKey('order_index')) {
      context.handle(
        _orderIndexMeta,
        orderIndex.isAcceptableOrUnknown(data['order_index']!, _orderIndexMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SubcategoryEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SubcategoryEntry(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color'],
      ),
      orderIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order_index'],
      )!,
    );
  }

  @override
  $SubcategoriesTable createAlias(String alias) {
    return $SubcategoriesTable(attachedDatabase, alias);
  }
}

class SubcategoryEntry extends DataClass
    implements Insertable<SubcategoryEntry> {
  final int updatedAt;
  final bool isDeleted;
  final String id;
  final String categoryId;
  final String name;
  final String? icon;
  final String? color;
  final int orderIndex;
  const SubcategoryEntry({
    required this.updatedAt,
    required this.isDeleted,
    required this.id,
    required this.categoryId,
    required this.name,
    this.icon,
    this.color,
    required this.orderIndex,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['id'] = Variable<String>(id);
    map['category_id'] = Variable<String>(categoryId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<String>(color);
    }
    map['order_index'] = Variable<int>(orderIndex);
    return map;
  }

  SubcategoriesCompanion toCompanion(bool nullToAbsent) {
    return SubcategoriesCompanion(
      updatedAt: Value(updatedAt),
      isDeleted: Value(isDeleted),
      id: Value(id),
      categoryId: Value(categoryId),
      name: Value(name),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
      orderIndex: Value(orderIndex),
    );
  }

  factory SubcategoryEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SubcategoryEntry(
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      id: serializer.fromJson<String>(json['id']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      name: serializer.fromJson<String>(json['name']),
      icon: serializer.fromJson<String?>(json['icon']),
      color: serializer.fromJson<String?>(json['color']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'id': serializer.toJson<String>(id),
      'categoryId': serializer.toJson<String>(categoryId),
      'name': serializer.toJson<String>(name),
      'icon': serializer.toJson<String?>(icon),
      'color': serializer.toJson<String?>(color),
      'orderIndex': serializer.toJson<int>(orderIndex),
    };
  }

  SubcategoryEntry copyWith({
    int? updatedAt,
    bool? isDeleted,
    String? id,
    String? categoryId,
    String? name,
    Value<String?> icon = const Value.absent(),
    Value<String?> color = const Value.absent(),
    int? orderIndex,
  }) => SubcategoryEntry(
    updatedAt: updatedAt ?? this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    id: id ?? this.id,
    categoryId: categoryId ?? this.categoryId,
    name: name ?? this.name,
    icon: icon.present ? icon.value : this.icon,
    color: color.present ? color.value : this.color,
    orderIndex: orderIndex ?? this.orderIndex,
  );
  SubcategoryEntry copyWithCompanion(SubcategoriesCompanion data) {
    return SubcategoryEntry(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      id: data.id.present ? data.id.value : this.id,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      name: data.name.present ? data.name.value : this.name,
      icon: data.icon.present ? data.icon.value : this.icon,
      color: data.color.present ? data.color.value : this.color,
      orderIndex: data.orderIndex.present
          ? data.orderIndex.value
          : this.orderIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SubcategoryEntry(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('orderIndex: $orderIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    isDeleted,
    id,
    categoryId,
    name,
    icon,
    color,
    orderIndex,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SubcategoryEntry &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.id == this.id &&
          other.categoryId == this.categoryId &&
          other.name == this.name &&
          other.icon == this.icon &&
          other.color == this.color &&
          other.orderIndex == this.orderIndex);
}

class SubcategoriesCompanion extends UpdateCompanion<SubcategoryEntry> {
  final Value<int> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> id;
  final Value<String> categoryId;
  final Value<String> name;
  final Value<String?> icon;
  final Value<String?> color;
  final Value<int> orderIndex;
  final Value<int> rowid;
  const SubcategoriesCompanion({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.id = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.name = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SubcategoriesCompanion.insert({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String id,
    required String categoryId,
    required String name,
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       categoryId = Value(categoryId),
       name = Value(name);
  static Insertable<SubcategoryEntry> custom({
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? id,
    Expression<String>? categoryId,
    Expression<String>? name,
    Expression<String>? icon,
    Expression<String>? color,
    Expression<int>? orderIndex,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (id != null) 'id': id,
      if (categoryId != null) 'category_id': categoryId,
      if (name != null) 'name': name,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (orderIndex != null) 'order_index': orderIndex,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SubcategoriesCompanion copyWith({
    Value<int>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? id,
    Value<String>? categoryId,
    Value<String>? name,
    Value<String?>? icon,
    Value<String?>? color,
    Value<int>? orderIndex,
    Value<int>? rowid,
  }) {
    return SubcategoriesCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      orderIndex: orderIndex ?? this.orderIndex,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SubcategoriesCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MonthsTable extends Months with TableInfo<$MonthsTable, MonthEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MonthsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exchangeRateUsdEurMeta =
      const VerificationMeta('exchangeRateUsdEur');
  @override
  late final GeneratedColumn<double> exchangeRateUsdEur =
      GeneratedColumn<double>(
        'exchange_rate_usd_eur',
        aliasedName,
        false,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
        defaultValue: const Constant(0.89),
      );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    isDeleted,
    id,
    title,
    exchangeRateUsdEur,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'months';
  @override
  VerificationContext validateIntegrity(
    Insertable<MonthEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('exchange_rate_usd_eur')) {
      context.handle(
        _exchangeRateUsdEurMeta,
        exchangeRateUsdEur.isAcceptableOrUnknown(
          data['exchange_rate_usd_eur']!,
          _exchangeRateUsdEurMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MonthEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MonthEntry(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      exchangeRateUsdEur: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}exchange_rate_usd_eur'],
      )!,
    );
  }

  @override
  $MonthsTable createAlias(String alias) {
    return $MonthsTable(attachedDatabase, alias);
  }
}

class MonthEntry extends DataClass implements Insertable<MonthEntry> {
  final int updatedAt;
  final bool isDeleted;
  final String id;
  final String title;
  final double exchangeRateUsdEur;
  const MonthEntry({
    required this.updatedAt,
    required this.isDeleted,
    required this.id,
    required this.title,
    required this.exchangeRateUsdEur,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['exchange_rate_usd_eur'] = Variable<double>(exchangeRateUsdEur);
    return map;
  }

  MonthsCompanion toCompanion(bool nullToAbsent) {
    return MonthsCompanion(
      updatedAt: Value(updatedAt),
      isDeleted: Value(isDeleted),
      id: Value(id),
      title: Value(title),
      exchangeRateUsdEur: Value(exchangeRateUsdEur),
    );
  }

  factory MonthEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MonthEntry(
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      exchangeRateUsdEur: serializer.fromJson<double>(
        json['exchangeRateUsdEur'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'exchangeRateUsdEur': serializer.toJson<double>(exchangeRateUsdEur),
    };
  }

  MonthEntry copyWith({
    int? updatedAt,
    bool? isDeleted,
    String? id,
    String? title,
    double? exchangeRateUsdEur,
  }) => MonthEntry(
    updatedAt: updatedAt ?? this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    id: id ?? this.id,
    title: title ?? this.title,
    exchangeRateUsdEur: exchangeRateUsdEur ?? this.exchangeRateUsdEur,
  );
  MonthEntry copyWithCompanion(MonthsCompanion data) {
    return MonthEntry(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      exchangeRateUsdEur: data.exchangeRateUsdEur.present
          ? data.exchangeRateUsdEur.value
          : this.exchangeRateUsdEur,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MonthEntry(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('exchangeRateUsdEur: $exchangeRateUsdEur')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(updatedAt, isDeleted, id, title, exchangeRateUsdEur);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MonthEntry &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.id == this.id &&
          other.title == this.title &&
          other.exchangeRateUsdEur == this.exchangeRateUsdEur);
}

class MonthsCompanion extends UpdateCompanion<MonthEntry> {
  final Value<int> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> id;
  final Value<String> title;
  final Value<double> exchangeRateUsdEur;
  final Value<int> rowid;
  const MonthsCompanion({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.exchangeRateUsdEur = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MonthsCompanion.insert({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String id,
    required String title,
    this.exchangeRateUsdEur = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title);
  static Insertable<MonthEntry> custom({
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? id,
    Expression<String>? title,
    Expression<double>? exchangeRateUsdEur,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (exchangeRateUsdEur != null)
        'exchange_rate_usd_eur': exchangeRateUsdEur,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MonthsCompanion copyWith({
    Value<int>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? id,
    Value<String>? title,
    Value<double>? exchangeRateUsdEur,
    Value<int>? rowid,
  }) {
    return MonthsCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      id: id ?? this.id,
      title: title ?? this.title,
      exchangeRateUsdEur: exchangeRateUsdEur ?? this.exchangeRateUsdEur,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (exchangeRateUsdEur.present) {
      map['exchange_rate_usd_eur'] = Variable<double>(exchangeRateUsdEur.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MonthsCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('exchangeRateUsdEur: $exchangeRateUsdEur, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MonthOpeningBalancesTable extends MonthOpeningBalances
    with TableInfo<$MonthOpeningBalancesTable, MonthOpeningBalanceEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MonthOpeningBalancesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _monthIdMeta = const VerificationMeta(
    'monthId',
  );
  @override
  late final GeneratedColumn<String> monthId = GeneratedColumn<String>(
    'month_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountNameMeta = const VerificationMeta(
    'accountName',
  );
  @override
  late final GeneratedColumn<String> accountName = GeneratedColumn<String>(
    'account_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _balanceMeta = const VerificationMeta(
    'balance',
  );
  @override
  late final GeneratedColumn<double> balance = GeneratedColumn<double>(
    'balance',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    isDeleted,
    monthId,
    accountName,
    balance,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'month_opening_balances';
  @override
  VerificationContext validateIntegrity(
    Insertable<MonthOpeningBalanceEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('month_id')) {
      context.handle(
        _monthIdMeta,
        monthId.isAcceptableOrUnknown(data['month_id']!, _monthIdMeta),
      );
    } else if (isInserting) {
      context.missing(_monthIdMeta);
    }
    if (data.containsKey('account_name')) {
      context.handle(
        _accountNameMeta,
        accountName.isAcceptableOrUnknown(
          data['account_name']!,
          _accountNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accountNameMeta);
    }
    if (data.containsKey('balance')) {
      context.handle(
        _balanceMeta,
        balance.isAcceptableOrUnknown(data['balance']!, _balanceMeta),
      );
    } else if (isInserting) {
      context.missing(_balanceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {monthId, accountName};
  @override
  MonthOpeningBalanceEntry map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MonthOpeningBalanceEntry(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      monthId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}month_id'],
      )!,
      accountName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_name'],
      )!,
      balance: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}balance'],
      )!,
    );
  }

  @override
  $MonthOpeningBalancesTable createAlias(String alias) {
    return $MonthOpeningBalancesTable(attachedDatabase, alias);
  }
}

class MonthOpeningBalanceEntry extends DataClass
    implements Insertable<MonthOpeningBalanceEntry> {
  final int updatedAt;
  final bool isDeleted;
  final String monthId;
  final String accountName;
  final double balance;
  const MonthOpeningBalanceEntry({
    required this.updatedAt,
    required this.isDeleted,
    required this.monthId,
    required this.accountName,
    required this.balance,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['month_id'] = Variable<String>(monthId);
    map['account_name'] = Variable<String>(accountName);
    map['balance'] = Variable<double>(balance);
    return map;
  }

  MonthOpeningBalancesCompanion toCompanion(bool nullToAbsent) {
    return MonthOpeningBalancesCompanion(
      updatedAt: Value(updatedAt),
      isDeleted: Value(isDeleted),
      monthId: Value(monthId),
      accountName: Value(accountName),
      balance: Value(balance),
    );
  }

  factory MonthOpeningBalanceEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MonthOpeningBalanceEntry(
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      monthId: serializer.fromJson<String>(json['monthId']),
      accountName: serializer.fromJson<String>(json['accountName']),
      balance: serializer.fromJson<double>(json['balance']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'monthId': serializer.toJson<String>(monthId),
      'accountName': serializer.toJson<String>(accountName),
      'balance': serializer.toJson<double>(balance),
    };
  }

  MonthOpeningBalanceEntry copyWith({
    int? updatedAt,
    bool? isDeleted,
    String? monthId,
    String? accountName,
    double? balance,
  }) => MonthOpeningBalanceEntry(
    updatedAt: updatedAt ?? this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    monthId: monthId ?? this.monthId,
    accountName: accountName ?? this.accountName,
    balance: balance ?? this.balance,
  );
  MonthOpeningBalanceEntry copyWithCompanion(
    MonthOpeningBalancesCompanion data,
  ) {
    return MonthOpeningBalanceEntry(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      monthId: data.monthId.present ? data.monthId.value : this.monthId,
      accountName: data.accountName.present
          ? data.accountName.value
          : this.accountName,
      balance: data.balance.present ? data.balance.value : this.balance,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MonthOpeningBalanceEntry(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('monthId: $monthId, ')
          ..write('accountName: $accountName, ')
          ..write('balance: $balance')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(updatedAt, isDeleted, monthId, accountName, balance);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MonthOpeningBalanceEntry &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.monthId == this.monthId &&
          other.accountName == this.accountName &&
          other.balance == this.balance);
}

class MonthOpeningBalancesCompanion
    extends UpdateCompanion<MonthOpeningBalanceEntry> {
  final Value<int> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> monthId;
  final Value<String> accountName;
  final Value<double> balance;
  final Value<int> rowid;
  const MonthOpeningBalancesCompanion({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.monthId = const Value.absent(),
    this.accountName = const Value.absent(),
    this.balance = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MonthOpeningBalancesCompanion.insert({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String monthId,
    required String accountName,
    required double balance,
    this.rowid = const Value.absent(),
  }) : monthId = Value(monthId),
       accountName = Value(accountName),
       balance = Value(balance);
  static Insertable<MonthOpeningBalanceEntry> custom({
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? monthId,
    Expression<String>? accountName,
    Expression<double>? balance,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (monthId != null) 'month_id': monthId,
      if (accountName != null) 'account_name': accountName,
      if (balance != null) 'balance': balance,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MonthOpeningBalancesCompanion copyWith({
    Value<int>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? monthId,
    Value<String>? accountName,
    Value<double>? balance,
    Value<int>? rowid,
  }) {
    return MonthOpeningBalancesCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      monthId: monthId ?? this.monthId,
      accountName: accountName ?? this.accountName,
      balance: balance ?? this.balance,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (monthId.present) {
      map['month_id'] = Variable<String>(monthId.value);
    }
    if (accountName.present) {
      map['account_name'] = Variable<String>(accountName.value);
    }
    if (balance.present) {
      map['balance'] = Variable<double>(balance.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MonthOpeningBalancesCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('monthId: $monthId, ')
          ..write('accountName: $accountName, ')
          ..write('balance: $balance, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransactionsTable extends Transactions
    with TableInfo<$TransactionsTable, TransactionEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _monthIdMeta = const VerificationMeta(
    'monthId',
  );
  @override
  late final GeneratedColumn<String> monthId = GeneratedColumn<String>(
    'month_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subcategoryMeta = const VerificationMeta(
    'subcategory',
  );
  @override
  late final GeneratedColumn<String> subcategory = GeneratedColumn<String>(
    'subcategory',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _accountMeta = const VerificationMeta(
    'account',
  );
  @override
  late final GeneratedColumn<String> account = GeneratedColumn<String>(
    'account',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('EUR'),
  );
  static const VerificationMeta _businessPercentMeta = const VerificationMeta(
    'businessPercent',
  );
  @override
  late final GeneratedColumn<int> businessPercent = GeneratedColumn<int>(
    'business_percent',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isTaxDeductionMeta = const VerificationMeta(
    'isTaxDeduction',
  );
  @override
  late final GeneratedColumn<bool> isTaxDeduction = GeneratedColumn<bool>(
    'is_tax_deduction',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_tax_deduction" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _taxRoleMeta = const VerificationMeta(
    'taxRole',
  );
  @override
  late final GeneratedColumn<String> taxRole = GeneratedColumn<String>(
    'tax_role',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    isDeleted,
    id,
    monthId,
    date,
    category,
    subcategory,
    note,
    account,
    amount,
    currency,
    businessPercent,
    isTaxDeduction,
    taxRole,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(
    Insertable<TransactionEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('month_id')) {
      context.handle(
        _monthIdMeta,
        monthId.isAcceptableOrUnknown(data['month_id']!, _monthIdMeta),
      );
    } else if (isInserting) {
      context.missing(_monthIdMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('subcategory')) {
      context.handle(
        _subcategoryMeta,
        subcategory.isAcceptableOrUnknown(
          data['subcategory']!,
          _subcategoryMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('account')) {
      context.handle(
        _accountMeta,
        account.isAcceptableOrUnknown(data['account']!, _accountMeta),
      );
    } else if (isInserting) {
      context.missing(_accountMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    if (data.containsKey('business_percent')) {
      context.handle(
        _businessPercentMeta,
        businessPercent.isAcceptableOrUnknown(
          data['business_percent']!,
          _businessPercentMeta,
        ),
      );
    }
    if (data.containsKey('is_tax_deduction')) {
      context.handle(
        _isTaxDeductionMeta,
        isTaxDeduction.isAcceptableOrUnknown(
          data['is_tax_deduction']!,
          _isTaxDeductionMeta,
        ),
      );
    }
    if (data.containsKey('tax_role')) {
      context.handle(
        _taxRoleMeta,
        taxRole.isAcceptableOrUnknown(data['tax_role']!, _taxRoleMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TransactionEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransactionEntry(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      monthId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}month_id'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      subcategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subcategory'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      account: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}amount'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      businessPercent: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}business_percent'],
      ),
      isTaxDeduction: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_tax_deduction'],
      )!,
      taxRole: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tax_role'],
      ),
    );
  }

  @override
  $TransactionsTable createAlias(String alias) {
    return $TransactionsTable(attachedDatabase, alias);
  }
}

class TransactionEntry extends DataClass
    implements Insertable<TransactionEntry> {
  final int updatedAt;
  final bool isDeleted;
  final String id;
  final String monthId;
  final String date;
  final String category;
  final String subcategory;
  final String note;
  final String account;
  final double amount;
  final String currency;
  final int? businessPercent;
  final bool isTaxDeduction;
  final String? taxRole;
  const TransactionEntry({
    required this.updatedAt,
    required this.isDeleted,
    required this.id,
    required this.monthId,
    required this.date,
    required this.category,
    required this.subcategory,
    required this.note,
    required this.account,
    required this.amount,
    required this.currency,
    this.businessPercent,
    required this.isTaxDeduction,
    this.taxRole,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['id'] = Variable<String>(id);
    map['month_id'] = Variable<String>(monthId);
    map['date'] = Variable<String>(date);
    map['category'] = Variable<String>(category);
    map['subcategory'] = Variable<String>(subcategory);
    map['note'] = Variable<String>(note);
    map['account'] = Variable<String>(account);
    map['amount'] = Variable<double>(amount);
    map['currency'] = Variable<String>(currency);
    if (!nullToAbsent || businessPercent != null) {
      map['business_percent'] = Variable<int>(businessPercent);
    }
    map['is_tax_deduction'] = Variable<bool>(isTaxDeduction);
    if (!nullToAbsent || taxRole != null) {
      map['tax_role'] = Variable<String>(taxRole);
    }
    return map;
  }

  TransactionsCompanion toCompanion(bool nullToAbsent) {
    return TransactionsCompanion(
      updatedAt: Value(updatedAt),
      isDeleted: Value(isDeleted),
      id: Value(id),
      monthId: Value(monthId),
      date: Value(date),
      category: Value(category),
      subcategory: Value(subcategory),
      note: Value(note),
      account: Value(account),
      amount: Value(amount),
      currency: Value(currency),
      businessPercent: businessPercent == null && nullToAbsent
          ? const Value.absent()
          : Value(businessPercent),
      isTaxDeduction: Value(isTaxDeduction),
      taxRole: taxRole == null && nullToAbsent
          ? const Value.absent()
          : Value(taxRole),
    );
  }

  factory TransactionEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransactionEntry(
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      id: serializer.fromJson<String>(json['id']),
      monthId: serializer.fromJson<String>(json['monthId']),
      date: serializer.fromJson<String>(json['date']),
      category: serializer.fromJson<String>(json['category']),
      subcategory: serializer.fromJson<String>(json['subcategory']),
      note: serializer.fromJson<String>(json['note']),
      account: serializer.fromJson<String>(json['account']),
      amount: serializer.fromJson<double>(json['amount']),
      currency: serializer.fromJson<String>(json['currency']),
      businessPercent: serializer.fromJson<int?>(json['businessPercent']),
      isTaxDeduction: serializer.fromJson<bool>(json['isTaxDeduction']),
      taxRole: serializer.fromJson<String?>(json['taxRole']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'id': serializer.toJson<String>(id),
      'monthId': serializer.toJson<String>(monthId),
      'date': serializer.toJson<String>(date),
      'category': serializer.toJson<String>(category),
      'subcategory': serializer.toJson<String>(subcategory),
      'note': serializer.toJson<String>(note),
      'account': serializer.toJson<String>(account),
      'amount': serializer.toJson<double>(amount),
      'currency': serializer.toJson<String>(currency),
      'businessPercent': serializer.toJson<int?>(businessPercent),
      'isTaxDeduction': serializer.toJson<bool>(isTaxDeduction),
      'taxRole': serializer.toJson<String?>(taxRole),
    };
  }

  TransactionEntry copyWith({
    int? updatedAt,
    bool? isDeleted,
    String? id,
    String? monthId,
    String? date,
    String? category,
    String? subcategory,
    String? note,
    String? account,
    double? amount,
    String? currency,
    Value<int?> businessPercent = const Value.absent(),
    bool? isTaxDeduction,
    Value<String?> taxRole = const Value.absent(),
  }) => TransactionEntry(
    updatedAt: updatedAt ?? this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    id: id ?? this.id,
    monthId: monthId ?? this.monthId,
    date: date ?? this.date,
    category: category ?? this.category,
    subcategory: subcategory ?? this.subcategory,
    note: note ?? this.note,
    account: account ?? this.account,
    amount: amount ?? this.amount,
    currency: currency ?? this.currency,
    businessPercent: businessPercent.present
        ? businessPercent.value
        : this.businessPercent,
    isTaxDeduction: isTaxDeduction ?? this.isTaxDeduction,
    taxRole: taxRole.present ? taxRole.value : this.taxRole,
  );
  TransactionEntry copyWithCompanion(TransactionsCompanion data) {
    return TransactionEntry(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      id: data.id.present ? data.id.value : this.id,
      monthId: data.monthId.present ? data.monthId.value : this.monthId,
      date: data.date.present ? data.date.value : this.date,
      category: data.category.present ? data.category.value : this.category,
      subcategory: data.subcategory.present
          ? data.subcategory.value
          : this.subcategory,
      note: data.note.present ? data.note.value : this.note,
      account: data.account.present ? data.account.value : this.account,
      amount: data.amount.present ? data.amount.value : this.amount,
      currency: data.currency.present ? data.currency.value : this.currency,
      businessPercent: data.businessPercent.present
          ? data.businessPercent.value
          : this.businessPercent,
      isTaxDeduction: data.isTaxDeduction.present
          ? data.isTaxDeduction.value
          : this.isTaxDeduction,
      taxRole: data.taxRole.present ? data.taxRole.value : this.taxRole,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TransactionEntry(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('monthId: $monthId, ')
          ..write('date: $date, ')
          ..write('category: $category, ')
          ..write('subcategory: $subcategory, ')
          ..write('note: $note, ')
          ..write('account: $account, ')
          ..write('amount: $amount, ')
          ..write('currency: $currency, ')
          ..write('businessPercent: $businessPercent, ')
          ..write('isTaxDeduction: $isTaxDeduction, ')
          ..write('taxRole: $taxRole')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    isDeleted,
    id,
    monthId,
    date,
    category,
    subcategory,
    note,
    account,
    amount,
    currency,
    businessPercent,
    isTaxDeduction,
    taxRole,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransactionEntry &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.id == this.id &&
          other.monthId == this.monthId &&
          other.date == this.date &&
          other.category == this.category &&
          other.subcategory == this.subcategory &&
          other.note == this.note &&
          other.account == this.account &&
          other.amount == this.amount &&
          other.currency == this.currency &&
          other.businessPercent == this.businessPercent &&
          other.isTaxDeduction == this.isTaxDeduction &&
          other.taxRole == this.taxRole);
}

class TransactionsCompanion extends UpdateCompanion<TransactionEntry> {
  final Value<int> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> id;
  final Value<String> monthId;
  final Value<String> date;
  final Value<String> category;
  final Value<String> subcategory;
  final Value<String> note;
  final Value<String> account;
  final Value<double> amount;
  final Value<String> currency;
  final Value<int?> businessPercent;
  final Value<bool> isTaxDeduction;
  final Value<String?> taxRole;
  final Value<int> rowid;
  const TransactionsCompanion({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.id = const Value.absent(),
    this.monthId = const Value.absent(),
    this.date = const Value.absent(),
    this.category = const Value.absent(),
    this.subcategory = const Value.absent(),
    this.note = const Value.absent(),
    this.account = const Value.absent(),
    this.amount = const Value.absent(),
    this.currency = const Value.absent(),
    this.businessPercent = const Value.absent(),
    this.isTaxDeduction = const Value.absent(),
    this.taxRole = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionsCompanion.insert({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String id,
    required String monthId,
    required String date,
    required String category,
    this.subcategory = const Value.absent(),
    this.note = const Value.absent(),
    required String account,
    required double amount,
    this.currency = const Value.absent(),
    this.businessPercent = const Value.absent(),
    this.isTaxDeduction = const Value.absent(),
    this.taxRole = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       monthId = Value(monthId),
       date = Value(date),
       category = Value(category),
       account = Value(account),
       amount = Value(amount);
  static Insertable<TransactionEntry> custom({
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? id,
    Expression<String>? monthId,
    Expression<String>? date,
    Expression<String>? category,
    Expression<String>? subcategory,
    Expression<String>? note,
    Expression<String>? account,
    Expression<double>? amount,
    Expression<String>? currency,
    Expression<int>? businessPercent,
    Expression<bool>? isTaxDeduction,
    Expression<String>? taxRole,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (id != null) 'id': id,
      if (monthId != null) 'month_id': monthId,
      if (date != null) 'date': date,
      if (category != null) 'category': category,
      if (subcategory != null) 'subcategory': subcategory,
      if (note != null) 'note': note,
      if (account != null) 'account': account,
      if (amount != null) 'amount': amount,
      if (currency != null) 'currency': currency,
      if (businessPercent != null) 'business_percent': businessPercent,
      if (isTaxDeduction != null) 'is_tax_deduction': isTaxDeduction,
      if (taxRole != null) 'tax_role': taxRole,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionsCompanion copyWith({
    Value<int>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? id,
    Value<String>? monthId,
    Value<String>? date,
    Value<String>? category,
    Value<String>? subcategory,
    Value<String>? note,
    Value<String>? account,
    Value<double>? amount,
    Value<String>? currency,
    Value<int?>? businessPercent,
    Value<bool>? isTaxDeduction,
    Value<String?>? taxRole,
    Value<int>? rowid,
  }) {
    return TransactionsCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      id: id ?? this.id,
      monthId: monthId ?? this.monthId,
      date: date ?? this.date,
      category: category ?? this.category,
      subcategory: subcategory ?? this.subcategory,
      note: note ?? this.note,
      account: account ?? this.account,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      businessPercent: businessPercent ?? this.businessPercent,
      isTaxDeduction: isTaxDeduction ?? this.isTaxDeduction,
      taxRole: taxRole ?? this.taxRole,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (monthId.present) {
      map['month_id'] = Variable<String>(monthId.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (subcategory.present) {
      map['subcategory'] = Variable<String>(subcategory.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (account.present) {
      map['account'] = Variable<String>(account.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (businessPercent.present) {
      map['business_percent'] = Variable<int>(businessPercent.value);
    }
    if (isTaxDeduction.present) {
      map['is_tax_deduction'] = Variable<bool>(isTaxDeduction.value);
    }
    if (taxRole.present) {
      map['tax_role'] = Variable<String>(taxRole.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('monthId: $monthId, ')
          ..write('date: $date, ')
          ..write('category: $category, ')
          ..write('subcategory: $subcategory, ')
          ..write('note: $note, ')
          ..write('account: $account, ')
          ..write('amount: $amount, ')
          ..write('currency: $currency, ')
          ..write('businessPercent: $businessPercent, ')
          ..write('isTaxDeduction: $isTaxDeduction, ')
          ..write('taxRole: $taxRole, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransfersTable extends Transfers
    with TableInfo<$TransfersTable, TransferEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransfersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _monthIdMeta = const VerificationMeta(
    'monthId',
  );
  @override
  late final GeneratedColumn<String> monthId = GeneratedColumn<String>(
    'month_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _fromAccountMeta = const VerificationMeta(
    'fromAccount',
  );
  @override
  late final GeneratedColumn<String> fromAccount = GeneratedColumn<String>(
    'from_account',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toAccountMeta = const VerificationMeta(
    'toAccount',
  );
  @override
  late final GeneratedColumn<String> toAccount = GeneratedColumn<String>(
    'to_account',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('EUR'),
  );
  static const VerificationMeta _toAmountMeta = const VerificationMeta(
    'toAmount',
  );
  @override
  late final GeneratedColumn<double> toAmount = GeneratedColumn<double>(
    'to_amount',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _toCurrencyMeta = const VerificationMeta(
    'toCurrency',
  );
  @override
  late final GeneratedColumn<String> toCurrency = GeneratedColumn<String>(
    'to_currency',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    isDeleted,
    id,
    monthId,
    date,
    description,
    fromAccount,
    toAccount,
    amount,
    currency,
    toAmount,
    toCurrency,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transfers';
  @override
  VerificationContext validateIntegrity(
    Insertable<TransferEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('month_id')) {
      context.handle(
        _monthIdMeta,
        monthId.isAcceptableOrUnknown(data['month_id']!, _monthIdMeta),
      );
    } else if (isInserting) {
      context.missing(_monthIdMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('from_account')) {
      context.handle(
        _fromAccountMeta,
        fromAccount.isAcceptableOrUnknown(
          data['from_account']!,
          _fromAccountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fromAccountMeta);
    }
    if (data.containsKey('to_account')) {
      context.handle(
        _toAccountMeta,
        toAccount.isAcceptableOrUnknown(data['to_account']!, _toAccountMeta),
      );
    } else if (isInserting) {
      context.missing(_toAccountMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    if (data.containsKey('to_amount')) {
      context.handle(
        _toAmountMeta,
        toAmount.isAcceptableOrUnknown(data['to_amount']!, _toAmountMeta),
      );
    }
    if (data.containsKey('to_currency')) {
      context.handle(
        _toCurrencyMeta,
        toCurrency.isAcceptableOrUnknown(data['to_currency']!, _toCurrencyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TransferEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransferEntry(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      monthId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}month_id'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      fromAccount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}from_account'],
      )!,
      toAccount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}to_account'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}amount'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      toAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}to_amount'],
      ),
      toCurrency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}to_currency'],
      ),
    );
  }

  @override
  $TransfersTable createAlias(String alias) {
    return $TransfersTable(attachedDatabase, alias);
  }
}

class TransferEntry extends DataClass implements Insertable<TransferEntry> {
  final int updatedAt;
  final bool isDeleted;
  final String id;
  final String monthId;
  final String date;
  final String description;
  final String fromAccount;
  final String toAccount;
  final double amount;
  final String currency;
  final double? toAmount;
  final String? toCurrency;
  const TransferEntry({
    required this.updatedAt,
    required this.isDeleted,
    required this.id,
    required this.monthId,
    required this.date,
    required this.description,
    required this.fromAccount,
    required this.toAccount,
    required this.amount,
    required this.currency,
    this.toAmount,
    this.toCurrency,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['id'] = Variable<String>(id);
    map['month_id'] = Variable<String>(monthId);
    map['date'] = Variable<String>(date);
    map['description'] = Variable<String>(description);
    map['from_account'] = Variable<String>(fromAccount);
    map['to_account'] = Variable<String>(toAccount);
    map['amount'] = Variable<double>(amount);
    map['currency'] = Variable<String>(currency);
    if (!nullToAbsent || toAmount != null) {
      map['to_amount'] = Variable<double>(toAmount);
    }
    if (!nullToAbsent || toCurrency != null) {
      map['to_currency'] = Variable<String>(toCurrency);
    }
    return map;
  }

  TransfersCompanion toCompanion(bool nullToAbsent) {
    return TransfersCompanion(
      updatedAt: Value(updatedAt),
      isDeleted: Value(isDeleted),
      id: Value(id),
      monthId: Value(monthId),
      date: Value(date),
      description: Value(description),
      fromAccount: Value(fromAccount),
      toAccount: Value(toAccount),
      amount: Value(amount),
      currency: Value(currency),
      toAmount: toAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(toAmount),
      toCurrency: toCurrency == null && nullToAbsent
          ? const Value.absent()
          : Value(toCurrency),
    );
  }

  factory TransferEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransferEntry(
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      id: serializer.fromJson<String>(json['id']),
      monthId: serializer.fromJson<String>(json['monthId']),
      date: serializer.fromJson<String>(json['date']),
      description: serializer.fromJson<String>(json['description']),
      fromAccount: serializer.fromJson<String>(json['fromAccount']),
      toAccount: serializer.fromJson<String>(json['toAccount']),
      amount: serializer.fromJson<double>(json['amount']),
      currency: serializer.fromJson<String>(json['currency']),
      toAmount: serializer.fromJson<double?>(json['toAmount']),
      toCurrency: serializer.fromJson<String?>(json['toCurrency']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'id': serializer.toJson<String>(id),
      'monthId': serializer.toJson<String>(monthId),
      'date': serializer.toJson<String>(date),
      'description': serializer.toJson<String>(description),
      'fromAccount': serializer.toJson<String>(fromAccount),
      'toAccount': serializer.toJson<String>(toAccount),
      'amount': serializer.toJson<double>(amount),
      'currency': serializer.toJson<String>(currency),
      'toAmount': serializer.toJson<double?>(toAmount),
      'toCurrency': serializer.toJson<String?>(toCurrency),
    };
  }

  TransferEntry copyWith({
    int? updatedAt,
    bool? isDeleted,
    String? id,
    String? monthId,
    String? date,
    String? description,
    String? fromAccount,
    String? toAccount,
    double? amount,
    String? currency,
    Value<double?> toAmount = const Value.absent(),
    Value<String?> toCurrency = const Value.absent(),
  }) => TransferEntry(
    updatedAt: updatedAt ?? this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    id: id ?? this.id,
    monthId: monthId ?? this.monthId,
    date: date ?? this.date,
    description: description ?? this.description,
    fromAccount: fromAccount ?? this.fromAccount,
    toAccount: toAccount ?? this.toAccount,
    amount: amount ?? this.amount,
    currency: currency ?? this.currency,
    toAmount: toAmount.present ? toAmount.value : this.toAmount,
    toCurrency: toCurrency.present ? toCurrency.value : this.toCurrency,
  );
  TransferEntry copyWithCompanion(TransfersCompanion data) {
    return TransferEntry(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      id: data.id.present ? data.id.value : this.id,
      monthId: data.monthId.present ? data.monthId.value : this.monthId,
      date: data.date.present ? data.date.value : this.date,
      description: data.description.present
          ? data.description.value
          : this.description,
      fromAccount: data.fromAccount.present
          ? data.fromAccount.value
          : this.fromAccount,
      toAccount: data.toAccount.present ? data.toAccount.value : this.toAccount,
      amount: data.amount.present ? data.amount.value : this.amount,
      currency: data.currency.present ? data.currency.value : this.currency,
      toAmount: data.toAmount.present ? data.toAmount.value : this.toAmount,
      toCurrency: data.toCurrency.present
          ? data.toCurrency.value
          : this.toCurrency,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TransferEntry(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('monthId: $monthId, ')
          ..write('date: $date, ')
          ..write('description: $description, ')
          ..write('fromAccount: $fromAccount, ')
          ..write('toAccount: $toAccount, ')
          ..write('amount: $amount, ')
          ..write('currency: $currency, ')
          ..write('toAmount: $toAmount, ')
          ..write('toCurrency: $toCurrency')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    isDeleted,
    id,
    monthId,
    date,
    description,
    fromAccount,
    toAccount,
    amount,
    currency,
    toAmount,
    toCurrency,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransferEntry &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.id == this.id &&
          other.monthId == this.monthId &&
          other.date == this.date &&
          other.description == this.description &&
          other.fromAccount == this.fromAccount &&
          other.toAccount == this.toAccount &&
          other.amount == this.amount &&
          other.currency == this.currency &&
          other.toAmount == this.toAmount &&
          other.toCurrency == this.toCurrency);
}

class TransfersCompanion extends UpdateCompanion<TransferEntry> {
  final Value<int> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> id;
  final Value<String> monthId;
  final Value<String> date;
  final Value<String> description;
  final Value<String> fromAccount;
  final Value<String> toAccount;
  final Value<double> amount;
  final Value<String> currency;
  final Value<double?> toAmount;
  final Value<String?> toCurrency;
  final Value<int> rowid;
  const TransfersCompanion({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.id = const Value.absent(),
    this.monthId = const Value.absent(),
    this.date = const Value.absent(),
    this.description = const Value.absent(),
    this.fromAccount = const Value.absent(),
    this.toAccount = const Value.absent(),
    this.amount = const Value.absent(),
    this.currency = const Value.absent(),
    this.toAmount = const Value.absent(),
    this.toCurrency = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransfersCompanion.insert({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String id,
    required String monthId,
    required String date,
    this.description = const Value.absent(),
    required String fromAccount,
    required String toAccount,
    required double amount,
    this.currency = const Value.absent(),
    this.toAmount = const Value.absent(),
    this.toCurrency = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       monthId = Value(monthId),
       date = Value(date),
       fromAccount = Value(fromAccount),
       toAccount = Value(toAccount),
       amount = Value(amount);
  static Insertable<TransferEntry> custom({
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? id,
    Expression<String>? monthId,
    Expression<String>? date,
    Expression<String>? description,
    Expression<String>? fromAccount,
    Expression<String>? toAccount,
    Expression<double>? amount,
    Expression<String>? currency,
    Expression<double>? toAmount,
    Expression<String>? toCurrency,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (id != null) 'id': id,
      if (monthId != null) 'month_id': monthId,
      if (date != null) 'date': date,
      if (description != null) 'description': description,
      if (fromAccount != null) 'from_account': fromAccount,
      if (toAccount != null) 'to_account': toAccount,
      if (amount != null) 'amount': amount,
      if (currency != null) 'currency': currency,
      if (toAmount != null) 'to_amount': toAmount,
      if (toCurrency != null) 'to_currency': toCurrency,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransfersCompanion copyWith({
    Value<int>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? id,
    Value<String>? monthId,
    Value<String>? date,
    Value<String>? description,
    Value<String>? fromAccount,
    Value<String>? toAccount,
    Value<double>? amount,
    Value<String>? currency,
    Value<double?>? toAmount,
    Value<String?>? toCurrency,
    Value<int>? rowid,
  }) {
    return TransfersCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      id: id ?? this.id,
      monthId: monthId ?? this.monthId,
      date: date ?? this.date,
      description: description ?? this.description,
      fromAccount: fromAccount ?? this.fromAccount,
      toAccount: toAccount ?? this.toAccount,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      toAmount: toAmount ?? this.toAmount,
      toCurrency: toCurrency ?? this.toCurrency,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (monthId.present) {
      map['month_id'] = Variable<String>(monthId.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (fromAccount.present) {
      map['from_account'] = Variable<String>(fromAccount.value);
    }
    if (toAccount.present) {
      map['to_account'] = Variable<String>(toAccount.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (toAmount.present) {
      map['to_amount'] = Variable<double>(toAmount.value);
    }
    if (toCurrency.present) {
      map['to_currency'] = Variable<String>(toCurrency.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransfersCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('monthId: $monthId, ')
          ..write('date: $date, ')
          ..write('description: $description, ')
          ..write('fromAccount: $fromAccount, ')
          ..write('toAccount: $toAccount, ')
          ..write('amount: $amount, ')
          ..write('currency: $currency, ')
          ..write('toAmount: $toAmount, ')
          ..write('toCurrency: $toCurrency, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TaxAllowancesTable extends TaxAllowances
    with TableInfo<$TaxAllowancesTable, TaxAllowanceEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TaxAllowancesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _monthIdMeta = const VerificationMeta(
    'monthId',
  );
  @override
  late final GeneratedColumn<String> monthId = GeneratedColumn<String>(
    'month_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitTypeMeta = const VerificationMeta(
    'unitType',
  );
  @override
  late final GeneratedColumn<String> unitType = GeneratedColumn<String>(
    'unit_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('days'),
  );
  static const VerificationMeta _unitLabelMeta = const VerificationMeta(
    'unitLabel',
  );
  @override
  late final GeneratedColumn<String> unitLabel = GeneratedColumn<String>(
    'unit_label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('дні'),
  );
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<double> quantity = GeneratedColumn<double>(
    'quantity',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _ratePerUnitMeta = const VerificationMeta(
    'ratePerUnit',
  );
  @override
  late final GeneratedColumn<double> ratePerUnit = GeneratedColumn<double>(
    'rate_per_unit',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('EUR'),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    isDeleted,
    id,
    monthId,
    title,
    unitType,
    unitLabel,
    quantity,
    ratePerUnit,
    amount,
    currency,
    notes,
    icon,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tax_allowances';
  @override
  VerificationContext validateIntegrity(
    Insertable<TaxAllowanceEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('month_id')) {
      context.handle(
        _monthIdMeta,
        monthId.isAcceptableOrUnknown(data['month_id']!, _monthIdMeta),
      );
    } else if (isInserting) {
      context.missing(_monthIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('unit_type')) {
      context.handle(
        _unitTypeMeta,
        unitType.isAcceptableOrUnknown(data['unit_type']!, _unitTypeMeta),
      );
    }
    if (data.containsKey('unit_label')) {
      context.handle(
        _unitLabelMeta,
        unitLabel.isAcceptableOrUnknown(data['unit_label']!, _unitLabelMeta),
      );
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    }
    if (data.containsKey('rate_per_unit')) {
      context.handle(
        _ratePerUnitMeta,
        ratePerUnit.isAcceptableOrUnknown(
          data['rate_per_unit']!,
          _ratePerUnitMeta,
        ),
      );
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TaxAllowanceEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TaxAllowanceEntry(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      monthId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}month_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      unitType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit_type'],
      )!,
      unitLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit_label'],
      )!,
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}quantity'],
      )!,
      ratePerUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rate_per_unit'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}amount'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
    );
  }

  @override
  $TaxAllowancesTable createAlias(String alias) {
    return $TaxAllowancesTable(attachedDatabase, alias);
  }
}

class TaxAllowanceEntry extends DataClass
    implements Insertable<TaxAllowanceEntry> {
  final int updatedAt;
  final bool isDeleted;
  final String id;
  final String monthId;
  final String title;
  final String unitType;
  final String unitLabel;
  final double quantity;
  final double ratePerUnit;
  final double amount;
  final String currency;
  final String notes;
  final String? icon;
  const TaxAllowanceEntry({
    required this.updatedAt,
    required this.isDeleted,
    required this.id,
    required this.monthId,
    required this.title,
    required this.unitType,
    required this.unitLabel,
    required this.quantity,
    required this.ratePerUnit,
    required this.amount,
    required this.currency,
    required this.notes,
    this.icon,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['id'] = Variable<String>(id);
    map['month_id'] = Variable<String>(monthId);
    map['title'] = Variable<String>(title);
    map['unit_type'] = Variable<String>(unitType);
    map['unit_label'] = Variable<String>(unitLabel);
    map['quantity'] = Variable<double>(quantity);
    map['rate_per_unit'] = Variable<double>(ratePerUnit);
    map['amount'] = Variable<double>(amount);
    map['currency'] = Variable<String>(currency);
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    return map;
  }

  TaxAllowancesCompanion toCompanion(bool nullToAbsent) {
    return TaxAllowancesCompanion(
      updatedAt: Value(updatedAt),
      isDeleted: Value(isDeleted),
      id: Value(id),
      monthId: Value(monthId),
      title: Value(title),
      unitType: Value(unitType),
      unitLabel: Value(unitLabel),
      quantity: Value(quantity),
      ratePerUnit: Value(ratePerUnit),
      amount: Value(amount),
      currency: Value(currency),
      notes: Value(notes),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
    );
  }

  factory TaxAllowanceEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TaxAllowanceEntry(
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      id: serializer.fromJson<String>(json['id']),
      monthId: serializer.fromJson<String>(json['monthId']),
      title: serializer.fromJson<String>(json['title']),
      unitType: serializer.fromJson<String>(json['unitType']),
      unitLabel: serializer.fromJson<String>(json['unitLabel']),
      quantity: serializer.fromJson<double>(json['quantity']),
      ratePerUnit: serializer.fromJson<double>(json['ratePerUnit']),
      amount: serializer.fromJson<double>(json['amount']),
      currency: serializer.fromJson<String>(json['currency']),
      notes: serializer.fromJson<String>(json['notes']),
      icon: serializer.fromJson<String?>(json['icon']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'id': serializer.toJson<String>(id),
      'monthId': serializer.toJson<String>(monthId),
      'title': serializer.toJson<String>(title),
      'unitType': serializer.toJson<String>(unitType),
      'unitLabel': serializer.toJson<String>(unitLabel),
      'quantity': serializer.toJson<double>(quantity),
      'ratePerUnit': serializer.toJson<double>(ratePerUnit),
      'amount': serializer.toJson<double>(amount),
      'currency': serializer.toJson<String>(currency),
      'notes': serializer.toJson<String>(notes),
      'icon': serializer.toJson<String?>(icon),
    };
  }

  TaxAllowanceEntry copyWith({
    int? updatedAt,
    bool? isDeleted,
    String? id,
    String? monthId,
    String? title,
    String? unitType,
    String? unitLabel,
    double? quantity,
    double? ratePerUnit,
    double? amount,
    String? currency,
    String? notes,
    Value<String?> icon = const Value.absent(),
  }) => TaxAllowanceEntry(
    updatedAt: updatedAt ?? this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    id: id ?? this.id,
    monthId: monthId ?? this.monthId,
    title: title ?? this.title,
    unitType: unitType ?? this.unitType,
    unitLabel: unitLabel ?? this.unitLabel,
    quantity: quantity ?? this.quantity,
    ratePerUnit: ratePerUnit ?? this.ratePerUnit,
    amount: amount ?? this.amount,
    currency: currency ?? this.currency,
    notes: notes ?? this.notes,
    icon: icon.present ? icon.value : this.icon,
  );
  TaxAllowanceEntry copyWithCompanion(TaxAllowancesCompanion data) {
    return TaxAllowanceEntry(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      id: data.id.present ? data.id.value : this.id,
      monthId: data.monthId.present ? data.monthId.value : this.monthId,
      title: data.title.present ? data.title.value : this.title,
      unitType: data.unitType.present ? data.unitType.value : this.unitType,
      unitLabel: data.unitLabel.present ? data.unitLabel.value : this.unitLabel,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      ratePerUnit: data.ratePerUnit.present
          ? data.ratePerUnit.value
          : this.ratePerUnit,
      amount: data.amount.present ? data.amount.value : this.amount,
      currency: data.currency.present ? data.currency.value : this.currency,
      notes: data.notes.present ? data.notes.value : this.notes,
      icon: data.icon.present ? data.icon.value : this.icon,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TaxAllowanceEntry(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('monthId: $monthId, ')
          ..write('title: $title, ')
          ..write('unitType: $unitType, ')
          ..write('unitLabel: $unitLabel, ')
          ..write('quantity: $quantity, ')
          ..write('ratePerUnit: $ratePerUnit, ')
          ..write('amount: $amount, ')
          ..write('currency: $currency, ')
          ..write('notes: $notes, ')
          ..write('icon: $icon')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    isDeleted,
    id,
    monthId,
    title,
    unitType,
    unitLabel,
    quantity,
    ratePerUnit,
    amount,
    currency,
    notes,
    icon,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TaxAllowanceEntry &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.id == this.id &&
          other.monthId == this.monthId &&
          other.title == this.title &&
          other.unitType == this.unitType &&
          other.unitLabel == this.unitLabel &&
          other.quantity == this.quantity &&
          other.ratePerUnit == this.ratePerUnit &&
          other.amount == this.amount &&
          other.currency == this.currency &&
          other.notes == this.notes &&
          other.icon == this.icon);
}

class TaxAllowancesCompanion extends UpdateCompanion<TaxAllowanceEntry> {
  final Value<int> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> id;
  final Value<String> monthId;
  final Value<String> title;
  final Value<String> unitType;
  final Value<String> unitLabel;
  final Value<double> quantity;
  final Value<double> ratePerUnit;
  final Value<double> amount;
  final Value<String> currency;
  final Value<String> notes;
  final Value<String?> icon;
  final Value<int> rowid;
  const TaxAllowancesCompanion({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.id = const Value.absent(),
    this.monthId = const Value.absent(),
    this.title = const Value.absent(),
    this.unitType = const Value.absent(),
    this.unitLabel = const Value.absent(),
    this.quantity = const Value.absent(),
    this.ratePerUnit = const Value.absent(),
    this.amount = const Value.absent(),
    this.currency = const Value.absent(),
    this.notes = const Value.absent(),
    this.icon = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TaxAllowancesCompanion.insert({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String id,
    required String monthId,
    required String title,
    this.unitType = const Value.absent(),
    this.unitLabel = const Value.absent(),
    this.quantity = const Value.absent(),
    this.ratePerUnit = const Value.absent(),
    required double amount,
    this.currency = const Value.absent(),
    this.notes = const Value.absent(),
    this.icon = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       monthId = Value(monthId),
       title = Value(title),
       amount = Value(amount);
  static Insertable<TaxAllowanceEntry> custom({
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? id,
    Expression<String>? monthId,
    Expression<String>? title,
    Expression<String>? unitType,
    Expression<String>? unitLabel,
    Expression<double>? quantity,
    Expression<double>? ratePerUnit,
    Expression<double>? amount,
    Expression<String>? currency,
    Expression<String>? notes,
    Expression<String>? icon,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (id != null) 'id': id,
      if (monthId != null) 'month_id': monthId,
      if (title != null) 'title': title,
      if (unitType != null) 'unit_type': unitType,
      if (unitLabel != null) 'unit_label': unitLabel,
      if (quantity != null) 'quantity': quantity,
      if (ratePerUnit != null) 'rate_per_unit': ratePerUnit,
      if (amount != null) 'amount': amount,
      if (currency != null) 'currency': currency,
      if (notes != null) 'notes': notes,
      if (icon != null) 'icon': icon,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TaxAllowancesCompanion copyWith({
    Value<int>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? id,
    Value<String>? monthId,
    Value<String>? title,
    Value<String>? unitType,
    Value<String>? unitLabel,
    Value<double>? quantity,
    Value<double>? ratePerUnit,
    Value<double>? amount,
    Value<String>? currency,
    Value<String>? notes,
    Value<String?>? icon,
    Value<int>? rowid,
  }) {
    return TaxAllowancesCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      id: id ?? this.id,
      monthId: monthId ?? this.monthId,
      title: title ?? this.title,
      unitType: unitType ?? this.unitType,
      unitLabel: unitLabel ?? this.unitLabel,
      quantity: quantity ?? this.quantity,
      ratePerUnit: ratePerUnit ?? this.ratePerUnit,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      notes: notes ?? this.notes,
      icon: icon ?? this.icon,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (monthId.present) {
      map['month_id'] = Variable<String>(monthId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (unitType.present) {
      map['unit_type'] = Variable<String>(unitType.value);
    }
    if (unitLabel.present) {
      map['unit_label'] = Variable<String>(unitLabel.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<double>(quantity.value);
    }
    if (ratePerUnit.present) {
      map['rate_per_unit'] = Variable<double>(ratePerUnit.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TaxAllowancesCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('monthId: $monthId, ')
          ..write('title: $title, ')
          ..write('unitType: $unitType, ')
          ..write('unitLabel: $unitLabel, ')
          ..write('quantity: $quantity, ')
          ..write('ratePerUnit: $ratePerUnit, ')
          ..write('amount: $amount, ')
          ..write('currency: $currency, ')
          ..write('notes: $notes, ')
          ..write('icon: $icon, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BusinessAssetsTable extends BusinessAssets
    with TableInfo<$BusinessAssetsTable, BusinessAssetEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BusinessAssetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _purchaseDateMeta = const VerificationMeta(
    'purchaseDate',
  );
  @override
  late final GeneratedColumn<String> purchaseDate = GeneratedColumn<String>(
    'purchase_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _initialCostMeta = const VerificationMeta(
    'initialCost',
  );
  @override
  late final GeneratedColumn<double> initialCost = GeneratedColumn<double>(
    'initial_cost',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('EUR'),
  );
  static const VerificationMeta _usefulLifeMonthsMeta = const VerificationMeta(
    'usefulLifeMonths',
  );
  @override
  late final GeneratedColumn<int> usefulLifeMonths = GeneratedColumn<int>(
    'useful_life_months',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(36),
  );
  static const VerificationMeta _businessPercentMeta = const VerificationMeta(
    'businessPercent',
  );
  @override
  late final GeneratedColumn<int> businessPercent = GeneratedColumn<int>(
    'business_percent',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(100),
  );
  static const VerificationMeta _customMonthlyDepreciationMeta =
      const VerificationMeta('customMonthlyDepreciation');
  @override
  late final GeneratedColumn<double> customMonthlyDepreciation =
      GeneratedColumn<double>(
        'custom_monthly_depreciation',
        aliasedName,
        true,
        type: DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _isActiveMeta = const VerificationMeta(
    'isActive',
  );
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
    'is_active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_active" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    isDeleted,
    id,
    name,
    purchaseDate,
    initialCost,
    currency,
    usefulLifeMonths,
    businessPercent,
    customMonthlyDepreciation,
    notes,
    isActive,
    icon,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'business_assets';
  @override
  VerificationContext validateIntegrity(
    Insertable<BusinessAssetEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('purchase_date')) {
      context.handle(
        _purchaseDateMeta,
        purchaseDate.isAcceptableOrUnknown(
          data['purchase_date']!,
          _purchaseDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_purchaseDateMeta);
    }
    if (data.containsKey('initial_cost')) {
      context.handle(
        _initialCostMeta,
        initialCost.isAcceptableOrUnknown(
          data['initial_cost']!,
          _initialCostMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_initialCostMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    if (data.containsKey('useful_life_months')) {
      context.handle(
        _usefulLifeMonthsMeta,
        usefulLifeMonths.isAcceptableOrUnknown(
          data['useful_life_months']!,
          _usefulLifeMonthsMeta,
        ),
      );
    }
    if (data.containsKey('business_percent')) {
      context.handle(
        _businessPercentMeta,
        businessPercent.isAcceptableOrUnknown(
          data['business_percent']!,
          _businessPercentMeta,
        ),
      );
    }
    if (data.containsKey('custom_monthly_depreciation')) {
      context.handle(
        _customMonthlyDepreciationMeta,
        customMonthlyDepreciation.isAcceptableOrUnknown(
          data['custom_monthly_depreciation']!,
          _customMonthlyDepreciationMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('is_active')) {
      context.handle(
        _isActiveMeta,
        isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta),
      );
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BusinessAssetEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BusinessAssetEntry(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      purchaseDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}purchase_date'],
      )!,
      initialCost: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}initial_cost'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      usefulLifeMonths: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}useful_life_months'],
      )!,
      businessPercent: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}business_percent'],
      )!,
      customMonthlyDepreciation: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}custom_monthly_depreciation'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      isActive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_active'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
    );
  }

  @override
  $BusinessAssetsTable createAlias(String alias) {
    return $BusinessAssetsTable(attachedDatabase, alias);
  }
}

class BusinessAssetEntry extends DataClass
    implements Insertable<BusinessAssetEntry> {
  final int updatedAt;
  final bool isDeleted;
  final String id;
  final String name;
  final String purchaseDate;
  final double initialCost;
  final String currency;
  final int usefulLifeMonths;
  final int businessPercent;
  final double? customMonthlyDepreciation;
  final String notes;
  final bool isActive;
  final String? icon;
  const BusinessAssetEntry({
    required this.updatedAt,
    required this.isDeleted,
    required this.id,
    required this.name,
    required this.purchaseDate,
    required this.initialCost,
    required this.currency,
    required this.usefulLifeMonths,
    required this.businessPercent,
    this.customMonthlyDepreciation,
    required this.notes,
    required this.isActive,
    this.icon,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['purchase_date'] = Variable<String>(purchaseDate);
    map['initial_cost'] = Variable<double>(initialCost);
    map['currency'] = Variable<String>(currency);
    map['useful_life_months'] = Variable<int>(usefulLifeMonths);
    map['business_percent'] = Variable<int>(businessPercent);
    if (!nullToAbsent || customMonthlyDepreciation != null) {
      map['custom_monthly_depreciation'] = Variable<double>(
        customMonthlyDepreciation,
      );
    }
    map['notes'] = Variable<String>(notes);
    map['is_active'] = Variable<bool>(isActive);
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    return map;
  }

  BusinessAssetsCompanion toCompanion(bool nullToAbsent) {
    return BusinessAssetsCompanion(
      updatedAt: Value(updatedAt),
      isDeleted: Value(isDeleted),
      id: Value(id),
      name: Value(name),
      purchaseDate: Value(purchaseDate),
      initialCost: Value(initialCost),
      currency: Value(currency),
      usefulLifeMonths: Value(usefulLifeMonths),
      businessPercent: Value(businessPercent),
      customMonthlyDepreciation:
          customMonthlyDepreciation == null && nullToAbsent
          ? const Value.absent()
          : Value(customMonthlyDepreciation),
      notes: Value(notes),
      isActive: Value(isActive),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
    );
  }

  factory BusinessAssetEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BusinessAssetEntry(
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      purchaseDate: serializer.fromJson<String>(json['purchaseDate']),
      initialCost: serializer.fromJson<double>(json['initialCost']),
      currency: serializer.fromJson<String>(json['currency']),
      usefulLifeMonths: serializer.fromJson<int>(json['usefulLifeMonths']),
      businessPercent: serializer.fromJson<int>(json['businessPercent']),
      customMonthlyDepreciation: serializer.fromJson<double?>(
        json['customMonthlyDepreciation'],
      ),
      notes: serializer.fromJson<String>(json['notes']),
      isActive: serializer.fromJson<bool>(json['isActive']),
      icon: serializer.fromJson<String?>(json['icon']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'purchaseDate': serializer.toJson<String>(purchaseDate),
      'initialCost': serializer.toJson<double>(initialCost),
      'currency': serializer.toJson<String>(currency),
      'usefulLifeMonths': serializer.toJson<int>(usefulLifeMonths),
      'businessPercent': serializer.toJson<int>(businessPercent),
      'customMonthlyDepreciation': serializer.toJson<double?>(
        customMonthlyDepreciation,
      ),
      'notes': serializer.toJson<String>(notes),
      'isActive': serializer.toJson<bool>(isActive),
      'icon': serializer.toJson<String?>(icon),
    };
  }

  BusinessAssetEntry copyWith({
    int? updatedAt,
    bool? isDeleted,
    String? id,
    String? name,
    String? purchaseDate,
    double? initialCost,
    String? currency,
    int? usefulLifeMonths,
    int? businessPercent,
    Value<double?> customMonthlyDepreciation = const Value.absent(),
    String? notes,
    bool? isActive,
    Value<String?> icon = const Value.absent(),
  }) => BusinessAssetEntry(
    updatedAt: updatedAt ?? this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    id: id ?? this.id,
    name: name ?? this.name,
    purchaseDate: purchaseDate ?? this.purchaseDate,
    initialCost: initialCost ?? this.initialCost,
    currency: currency ?? this.currency,
    usefulLifeMonths: usefulLifeMonths ?? this.usefulLifeMonths,
    businessPercent: businessPercent ?? this.businessPercent,
    customMonthlyDepreciation: customMonthlyDepreciation.present
        ? customMonthlyDepreciation.value
        : this.customMonthlyDepreciation,
    notes: notes ?? this.notes,
    isActive: isActive ?? this.isActive,
    icon: icon.present ? icon.value : this.icon,
  );
  BusinessAssetEntry copyWithCompanion(BusinessAssetsCompanion data) {
    return BusinessAssetEntry(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      purchaseDate: data.purchaseDate.present
          ? data.purchaseDate.value
          : this.purchaseDate,
      initialCost: data.initialCost.present
          ? data.initialCost.value
          : this.initialCost,
      currency: data.currency.present ? data.currency.value : this.currency,
      usefulLifeMonths: data.usefulLifeMonths.present
          ? data.usefulLifeMonths.value
          : this.usefulLifeMonths,
      businessPercent: data.businessPercent.present
          ? data.businessPercent.value
          : this.businessPercent,
      customMonthlyDepreciation: data.customMonthlyDepreciation.present
          ? data.customMonthlyDepreciation.value
          : this.customMonthlyDepreciation,
      notes: data.notes.present ? data.notes.value : this.notes,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      icon: data.icon.present ? data.icon.value : this.icon,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BusinessAssetEntry(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('purchaseDate: $purchaseDate, ')
          ..write('initialCost: $initialCost, ')
          ..write('currency: $currency, ')
          ..write('usefulLifeMonths: $usefulLifeMonths, ')
          ..write('businessPercent: $businessPercent, ')
          ..write('customMonthlyDepreciation: $customMonthlyDepreciation, ')
          ..write('notes: $notes, ')
          ..write('isActive: $isActive, ')
          ..write('icon: $icon')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    updatedAt,
    isDeleted,
    id,
    name,
    purchaseDate,
    initialCost,
    currency,
    usefulLifeMonths,
    businessPercent,
    customMonthlyDepreciation,
    notes,
    isActive,
    icon,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BusinessAssetEntry &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.id == this.id &&
          other.name == this.name &&
          other.purchaseDate == this.purchaseDate &&
          other.initialCost == this.initialCost &&
          other.currency == this.currency &&
          other.usefulLifeMonths == this.usefulLifeMonths &&
          other.businessPercent == this.businessPercent &&
          other.customMonthlyDepreciation == this.customMonthlyDepreciation &&
          other.notes == this.notes &&
          other.isActive == this.isActive &&
          other.icon == this.icon);
}

class BusinessAssetsCompanion extends UpdateCompanion<BusinessAssetEntry> {
  final Value<int> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> id;
  final Value<String> name;
  final Value<String> purchaseDate;
  final Value<double> initialCost;
  final Value<String> currency;
  final Value<int> usefulLifeMonths;
  final Value<int> businessPercent;
  final Value<double?> customMonthlyDepreciation;
  final Value<String> notes;
  final Value<bool> isActive;
  final Value<String?> icon;
  final Value<int> rowid;
  const BusinessAssetsCompanion({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.purchaseDate = const Value.absent(),
    this.initialCost = const Value.absent(),
    this.currency = const Value.absent(),
    this.usefulLifeMonths = const Value.absent(),
    this.businessPercent = const Value.absent(),
    this.customMonthlyDepreciation = const Value.absent(),
    this.notes = const Value.absent(),
    this.isActive = const Value.absent(),
    this.icon = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BusinessAssetsCompanion.insert({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String id,
    required String name,
    required String purchaseDate,
    required double initialCost,
    this.currency = const Value.absent(),
    this.usefulLifeMonths = const Value.absent(),
    this.businessPercent = const Value.absent(),
    this.customMonthlyDepreciation = const Value.absent(),
    this.notes = const Value.absent(),
    this.isActive = const Value.absent(),
    this.icon = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       purchaseDate = Value(purchaseDate),
       initialCost = Value(initialCost);
  static Insertable<BusinessAssetEntry> custom({
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? purchaseDate,
    Expression<double>? initialCost,
    Expression<String>? currency,
    Expression<int>? usefulLifeMonths,
    Expression<int>? businessPercent,
    Expression<double>? customMonthlyDepreciation,
    Expression<String>? notes,
    Expression<bool>? isActive,
    Expression<String>? icon,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (purchaseDate != null) 'purchase_date': purchaseDate,
      if (initialCost != null) 'initial_cost': initialCost,
      if (currency != null) 'currency': currency,
      if (usefulLifeMonths != null) 'useful_life_months': usefulLifeMonths,
      if (businessPercent != null) 'business_percent': businessPercent,
      if (customMonthlyDepreciation != null)
        'custom_monthly_depreciation': customMonthlyDepreciation,
      if (notes != null) 'notes': notes,
      if (isActive != null) 'is_active': isActive,
      if (icon != null) 'icon': icon,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BusinessAssetsCompanion copyWith({
    Value<int>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? id,
    Value<String>? name,
    Value<String>? purchaseDate,
    Value<double>? initialCost,
    Value<String>? currency,
    Value<int>? usefulLifeMonths,
    Value<int>? businessPercent,
    Value<double?>? customMonthlyDepreciation,
    Value<String>? notes,
    Value<bool>? isActive,
    Value<String?>? icon,
    Value<int>? rowid,
  }) {
    return BusinessAssetsCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      id: id ?? this.id,
      name: name ?? this.name,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      initialCost: initialCost ?? this.initialCost,
      currency: currency ?? this.currency,
      usefulLifeMonths: usefulLifeMonths ?? this.usefulLifeMonths,
      businessPercent: businessPercent ?? this.businessPercent,
      customMonthlyDepreciation:
          customMonthlyDepreciation ?? this.customMonthlyDepreciation,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      icon: icon ?? this.icon,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (purchaseDate.present) {
      map['purchase_date'] = Variable<String>(purchaseDate.value);
    }
    if (initialCost.present) {
      map['initial_cost'] = Variable<double>(initialCost.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (usefulLifeMonths.present) {
      map['useful_life_months'] = Variable<int>(usefulLifeMonths.value);
    }
    if (businessPercent.present) {
      map['business_percent'] = Variable<int>(businessPercent.value);
    }
    if (customMonthlyDepreciation.present) {
      map['custom_monthly_depreciation'] = Variable<double>(
        customMonthlyDepreciation.value,
      );
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BusinessAssetsCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('purchaseDate: $purchaseDate, ')
          ..write('initialCost: $initialCost, ')
          ..write('currency: $currency, ')
          ..write('usefulLifeMonths: $usefulLifeMonths, ')
          ..write('businessPercent: $businessPercent, ')
          ..write('customMonthlyDepreciation: $customMonthlyDepreciation, ')
          ..write('notes: $notes, ')
          ..write('isActive: $isActive, ')
          ..write('icon: $icon, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CustomSvgIconsTable extends CustomSvgIcons
    with TableInfo<$CustomSvgIconsTable, CustomSvgIconEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomSvgIconsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('Мої SVG'),
  );
  static const VerificationMeta _svgStringMeta = const VerificationMeta(
    'svgString',
  );
  @override
  late final GeneratedColumn<String> svgString = GeneratedColumn<String>(
    'svg_string',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tagsMeta = const VerificationMeta('tags');
  @override
  late final GeneratedColumn<String> tags = GeneratedColumn<String>(
    'tags',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    updatedAt,
    isDeleted,
    id,
    name,
    category,
    svgString,
    tags,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'custom_svg_icons';
  @override
  VerificationContext validateIntegrity(
    Insertable<CustomSvgIconEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    }
    if (data.containsKey('svg_string')) {
      context.handle(
        _svgStringMeta,
        svgString.isAcceptableOrUnknown(data['svg_string']!, _svgStringMeta),
      );
    } else if (isInserting) {
      context.missing(_svgStringMeta);
    }
    if (data.containsKey('tags')) {
      context.handle(
        _tagsMeta,
        tags.isAcceptableOrUnknown(data['tags']!, _tagsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomSvgIconEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomSvgIconEntry(
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      svgString: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}svg_string'],
      )!,
      tags: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tags'],
      )!,
    );
  }

  @override
  $CustomSvgIconsTable createAlias(String alias) {
    return $CustomSvgIconsTable(attachedDatabase, alias);
  }
}

class CustomSvgIconEntry extends DataClass
    implements Insertable<CustomSvgIconEntry> {
  final int updatedAt;
  final bool isDeleted;
  final String id;
  final String name;
  final String category;
  final String svgString;
  final String tags;
  const CustomSvgIconEntry({
    required this.updatedAt,
    required this.isDeleted,
    required this.id,
    required this.name,
    required this.category,
    required this.svgString,
    required this.tags,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['category'] = Variable<String>(category);
    map['svg_string'] = Variable<String>(svgString);
    map['tags'] = Variable<String>(tags);
    return map;
  }

  CustomSvgIconsCompanion toCompanion(bool nullToAbsent) {
    return CustomSvgIconsCompanion(
      updatedAt: Value(updatedAt),
      isDeleted: Value(isDeleted),
      id: Value(id),
      name: Value(name),
      category: Value(category),
      svgString: Value(svgString),
      tags: Value(tags),
    );
  }

  factory CustomSvgIconEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomSvgIconEntry(
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      category: serializer.fromJson<String>(json['category']),
      svgString: serializer.fromJson<String>(json['svgString']),
      tags: serializer.fromJson<String>(json['tags']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'category': serializer.toJson<String>(category),
      'svgString': serializer.toJson<String>(svgString),
      'tags': serializer.toJson<String>(tags),
    };
  }

  CustomSvgIconEntry copyWith({
    int? updatedAt,
    bool? isDeleted,
    String? id,
    String? name,
    String? category,
    String? svgString,
    String? tags,
  }) => CustomSvgIconEntry(
    updatedAt: updatedAt ?? this.updatedAt,
    isDeleted: isDeleted ?? this.isDeleted,
    id: id ?? this.id,
    name: name ?? this.name,
    category: category ?? this.category,
    svgString: svgString ?? this.svgString,
    tags: tags ?? this.tags,
  );
  CustomSvgIconEntry copyWithCompanion(CustomSvgIconsCompanion data) {
    return CustomSvgIconEntry(
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      category: data.category.present ? data.category.value : this.category,
      svgString: data.svgString.present ? data.svgString.value : this.svgString,
      tags: data.tags.present ? data.tags.value : this.tags,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomSvgIconEntry(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('svgString: $svgString, ')
          ..write('tags: $tags')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(updatedAt, isDeleted, id, name, category, svgString, tags);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomSvgIconEntry &&
          other.updatedAt == this.updatedAt &&
          other.isDeleted == this.isDeleted &&
          other.id == this.id &&
          other.name == this.name &&
          other.category == this.category &&
          other.svgString == this.svgString &&
          other.tags == this.tags);
}

class CustomSvgIconsCompanion extends UpdateCompanion<CustomSvgIconEntry> {
  final Value<int> updatedAt;
  final Value<bool> isDeleted;
  final Value<String> id;
  final Value<String> name;
  final Value<String> category;
  final Value<String> svgString;
  final Value<String> tags;
  final Value<int> rowid;
  const CustomSvgIconsCompanion({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.category = const Value.absent(),
    this.svgString = const Value.absent(),
    this.tags = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CustomSvgIconsCompanion.insert({
    this.updatedAt = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required String id,
    required String name,
    this.category = const Value.absent(),
    required String svgString,
    this.tags = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       svgString = Value(svgString);
  static Insertable<CustomSvgIconEntry> custom({
    Expression<int>? updatedAt,
    Expression<bool>? isDeleted,
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? category,
    Expression<String>? svgString,
    Expression<String>? tags,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (category != null) 'category': category,
      if (svgString != null) 'svg_string': svgString,
      if (tags != null) 'tags': tags,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CustomSvgIconsCompanion copyWith({
    Value<int>? updatedAt,
    Value<bool>? isDeleted,
    Value<String>? id,
    Value<String>? name,
    Value<String>? category,
    Value<String>? svgString,
    Value<String>? tags,
    Value<int>? rowid,
  }) {
    return CustomSvgIconsCompanion(
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      svgString: svgString ?? this.svgString,
      tags: tags ?? this.tags,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (svgString.present) {
      map['svg_string'] = Variable<String>(svgString.value);
    }
    if (tags.present) {
      map['tags'] = Variable<String>(tags.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomSvgIconsCompanion(')
          ..write('updatedAt: $updatedAt, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('svgString: $svgString, ')
          ..write('tags: $tags, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncMetadataTable extends SyncMetadata
    with TableInfo<$SyncMetadataTable, SyncMetadataEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncMetadataTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_metadata';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncMetadataEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SyncMetadataEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncMetadataEntry(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SyncMetadataTable createAlias(String alias) {
    return $SyncMetadataTable(attachedDatabase, alias);
  }
}

class SyncMetadataEntry extends DataClass
    implements Insertable<SyncMetadataEntry> {
  final String key;
  final String value;
  const SyncMetadataEntry({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SyncMetadataCompanion toCompanion(bool nullToAbsent) {
    return SyncMetadataCompanion(key: Value(key), value: Value(value));
  }

  factory SyncMetadataEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncMetadataEntry(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  SyncMetadataEntry copyWith({String? key, String? value}) =>
      SyncMetadataEntry(key: key ?? this.key, value: value ?? this.value);
  SyncMetadataEntry copyWithCompanion(SyncMetadataCompanion data) {
    return SyncMetadataEntry(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncMetadataEntry(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncMetadataEntry &&
          other.key == this.key &&
          other.value == this.value);
}

class SyncMetadataCompanion extends UpdateCompanion<SyncMetadataEntry> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SyncMetadataCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncMetadataCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<SyncMetadataEntry> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncMetadataCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SyncMetadataCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncMetadataCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $AccountsTable accounts = $AccountsTable(this);
  late final $CategoriesTable categories = $CategoriesTable(this);
  late final $SubcategoriesTable subcategories = $SubcategoriesTable(this);
  late final $MonthsTable months = $MonthsTable(this);
  late final $MonthOpeningBalancesTable monthOpeningBalances =
      $MonthOpeningBalancesTable(this);
  late final $TransactionsTable transactions = $TransactionsTable(this);
  late final $TransfersTable transfers = $TransfersTable(this);
  late final $TaxAllowancesTable taxAllowances = $TaxAllowancesTable(this);
  late final $BusinessAssetsTable businessAssets = $BusinessAssetsTable(this);
  late final $CustomSvgIconsTable customSvgIcons = $CustomSvgIconsTable(this);
  late final $SyncMetadataTable syncMetadata = $SyncMetadataTable(this);
  late final Index idxMobMonthDeleted = Index(
    'idx_mob_month_deleted',
    'CREATE INDEX idx_mob_month_deleted ON month_opening_balances (month_id, is_deleted)',
  );
  late final Index idxMobUpdatedAt = Index(
    'idx_mob_updated_at',
    'CREATE INDEX idx_mob_updated_at ON month_opening_balances (updated_at)',
  );
  late final Index idxTxMonthDeleted = Index(
    'idx_tx_month_deleted',
    'CREATE INDEX idx_tx_month_deleted ON transactions (month_id, is_deleted)',
  );
  late final Index idxTxAccountDeleted = Index(
    'idx_tx_account_deleted',
    'CREATE INDEX idx_tx_account_deleted ON transactions (account, is_deleted)',
  );
  late final Index idxTxUpdatedAt = Index(
    'idx_tx_updated_at',
    'CREATE INDEX idx_tx_updated_at ON transactions (updated_at)',
  );
  late final Index idxTrMonthDeleted = Index(
    'idx_tr_month_deleted',
    'CREATE INDEX idx_tr_month_deleted ON transfers (month_id, is_deleted)',
  );
  late final Index idxTrUpdatedAt = Index(
    'idx_tr_updated_at',
    'CREATE INDEX idx_tr_updated_at ON transfers (updated_at)',
  );
  late final Index idxTaMonthDeleted = Index(
    'idx_ta_month_deleted',
    'CREATE INDEX idx_ta_month_deleted ON tax_allowances (month_id, is_deleted)',
  );
  late final Index idxTaUpdatedAt = Index(
    'idx_ta_updated_at',
    'CREATE INDEX idx_ta_updated_at ON tax_allowances (updated_at)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    accounts,
    categories,
    subcategories,
    months,
    monthOpeningBalances,
    transactions,
    transfers,
    taxAllowances,
    businessAssets,
    customSvgIcons,
    syncMetadata,
    idxMobMonthDeleted,
    idxMobUpdatedAt,
    idxTxMonthDeleted,
    idxTxAccountDeleted,
    idxTxUpdatedAt,
    idxTrMonthDeleted,
    idxTrUpdatedAt,
    idxTaMonthDeleted,
    idxTaUpdatedAt,
  ];
}

typedef $$AccountsTableCreateCompanionBuilder = AccountsCompanion Function({
  Value<int> updatedAt,
  Value<bool> isDeleted,
  required String id,
  required String name,
  Value<String> currency,
  Value<String?> icon,
  Value<String?> color,
  Value<bool> isCredit,
  Value<bool> isCash,
  Value<bool> isPaymentSystem,
  Value<bool> isBusiness,
  Value<double?> totalCreditAmount,
  Value<double?> monthlyPayment,
  Value<String?> creditStartDate,
  Value<bool> isArchived,
  Value<int> orderIndex,
  Value<int> rowid,
});
typedef $$AccountsTableUpdateCompanionBuilder = AccountsCompanion Function({
  Value<int> updatedAt,
  Value<bool> isDeleted,
  Value<String> id,
  Value<String> name,
  Value<String> currency,
  Value<String?> icon,
  Value<String?> color,
  Value<bool> isCredit,
  Value<bool> isCash,
  Value<bool> isPaymentSystem,
  Value<bool> isBusiness,
  Value<double?> totalCreditAmount,
  Value<double?> monthlyPayment,
  Value<String?> creditStartDate,
  Value<bool> isArchived,
  Value<int> orderIndex,
  Value<int> rowid,
});

class $$AccountsTableFilterComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCredit => $composableBuilder(
    column: $table.isCredit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCash => $composableBuilder(
    column: $table.isCash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPaymentSystem => $composableBuilder(
    column: $table.isPaymentSystem,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isBusiness => $composableBuilder(
    column: $table.isBusiness,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalCreditAmount => $composableBuilder(
    column: $table.totalCreditAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get monthlyPayment => $composableBuilder(
    column: $table.monthlyPayment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get creditStartDate => $composableBuilder(
    column: $table.creditStartDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AccountsTableOrderingComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCredit => $composableBuilder(
    column: $table.isCredit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCash => $composableBuilder(
    column: $table.isCash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPaymentSystem => $composableBuilder(
    column: $table.isPaymentSystem,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isBusiness => $composableBuilder(
    column: $table.isBusiness,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalCreditAmount => $composableBuilder(
    column: $table.totalCreditAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get monthlyPayment => $composableBuilder(
    column: $table.monthlyPayment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get creditStartDate => $composableBuilder(
    column: $table.creditStartDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AccountsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<bool> get isCredit =>
      $composableBuilder(column: $table.isCredit, builder: (column) => column);

  GeneratedColumn<bool> get isCash =>
      $composableBuilder(column: $table.isCash, builder: (column) => column);

  GeneratedColumn<bool> get isPaymentSystem => $composableBuilder(
    column: $table.isPaymentSystem,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isBusiness => $composableBuilder(
    column: $table.isBusiness,
    builder: (column) => column,
  );

  GeneratedColumn<double> get totalCreditAmount => $composableBuilder(
    column: $table.totalCreditAmount,
    builder: (column) => column,
  );

  GeneratedColumn<double> get monthlyPayment => $composableBuilder(
    column: $table.monthlyPayment,
    builder: (column) => column,
  );

  GeneratedColumn<String> get creditStartDate => $composableBuilder(
    column: $table.creditStartDate,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  GeneratedColumn<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => column,
  );
}

class $$AccountsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AccountsTable,
          AccountEntry,
          $$AccountsTableFilterComposer,
          $$AccountsTableOrderingComposer,
          $$AccountsTableAnnotationComposer,
          $$AccountsTableCreateCompanionBuilder,
          $$AccountsTableUpdateCompanionBuilder,
          (
            AccountEntry,
            BaseReferences<_$AppDatabase, $AccountsTable, AccountEntry>,
          ),
          AccountEntry,
          PrefetchHooks Function()
        > {
  $$AccountsTableTableManager(_$AppDatabase db, $AccountsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<bool> isCredit = const Value.absent(),
                Value<bool> isCash = const Value.absent(),
                Value<bool> isPaymentSystem = const Value.absent(),
                Value<bool> isBusiness = const Value.absent(),
                Value<double?> totalCreditAmount = const Value.absent(),
                Value<double?> monthlyPayment = const Value.absent(),
                Value<String?> creditStartDate = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> orderIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountsCompanion(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                name: name,
                currency: currency,
                icon: icon,
                color: color,
                isCredit: isCredit,
                isCash: isCash,
                isPaymentSystem: isPaymentSystem,
                isBusiness: isBusiness,
                totalCreditAmount: totalCreditAmount,
                monthlyPayment: monthlyPayment,
                creditStartDate: creditStartDate,
                isArchived: isArchived,
                orderIndex: orderIndex,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required String id,
                required String name,
                Value<String> currency = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<bool> isCredit = const Value.absent(),
                Value<bool> isCash = const Value.absent(),
                Value<bool> isPaymentSystem = const Value.absent(),
                Value<bool> isBusiness = const Value.absent(),
                Value<double?> totalCreditAmount = const Value.absent(),
                Value<double?> monthlyPayment = const Value.absent(),
                Value<String?> creditStartDate = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> orderIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountsCompanion.insert(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                name: name,
                currency: currency,
                icon: icon,
                color: color,
                isCredit: isCredit,
                isCash: isCash,
                isPaymentSystem: isPaymentSystem,
                isBusiness: isBusiness,
                totalCreditAmount: totalCreditAmount,
                monthlyPayment: monthlyPayment,
                creditStartDate: creditStartDate,
                isArchived: isArchived,
                orderIndex: orderIndex,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AccountsTable, AccountEntry>(table),
                  BaseReferences<_$AppDatabase, $AccountsTable, AccountEntry>(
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

typedef $$AccountsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AccountsTable,
      AccountEntry,
      $$AccountsTableFilterComposer,
      $$AccountsTableOrderingComposer,
      $$AccountsTableAnnotationComposer,
      $$AccountsTableCreateCompanionBuilder,
      $$AccountsTableUpdateCompanionBuilder,
      (
        AccountEntry,
        BaseReferences<_$AppDatabase, $AccountsTable, AccountEntry>,
      ),
      AccountEntry,
      PrefetchHooks Function()
    >;
typedef $$CategoriesTableCreateCompanionBuilder = CategoriesCompanion Function({
  Value<int> updatedAt,
  Value<bool> isDeleted,
  required String id,
  required String name,
  Value<String?> icon,
  Value<String?> color,
  Value<bool> isIncome,
  Value<bool> isTransfer,
  Value<int> orderIndex,
  Value<int> rowid,
});
typedef $$CategoriesTableUpdateCompanionBuilder = CategoriesCompanion Function({
  Value<int> updatedAt,
  Value<bool> isDeleted,
  Value<String> id,
  Value<String> name,
  Value<String?> icon,
  Value<String?> color,
  Value<bool> isIncome,
  Value<bool> isTransfer,
  Value<int> orderIndex,
  Value<int> rowid,
});

class $$CategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isIncome => $composableBuilder(
    column: $table.isIncome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isTransfer => $composableBuilder(
    column: $table.isTransfer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isIncome => $composableBuilder(
    column: $table.isIncome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isTransfer => $composableBuilder(
    column: $table.isTransfer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<bool> get isIncome =>
      $composableBuilder(column: $table.isIncome, builder: (column) => column);

  GeneratedColumn<bool> get isTransfer => $composableBuilder(
    column: $table.isTransfer,
    builder: (column) => column,
  );

  GeneratedColumn<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => column,
  );
}

class $$CategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoriesTable,
          CategoryEntry,
          $$CategoriesTableFilterComposer,
          $$CategoriesTableOrderingComposer,
          $$CategoriesTableAnnotationComposer,
          $$CategoriesTableCreateCompanionBuilder,
          $$CategoriesTableUpdateCompanionBuilder,
          (
            CategoryEntry,
            BaseReferences<_$AppDatabase, $CategoriesTable, CategoryEntry>,
          ),
          CategoryEntry,
          PrefetchHooks Function()
        > {
  $$CategoriesTableTableManager(_$AppDatabase db, $CategoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<bool> isIncome = const Value.absent(),
                Value<bool> isTransfer = const Value.absent(),
                Value<int> orderIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                name: name,
                icon: icon,
                color: color,
                isIncome: isIncome,
                isTransfer: isTransfer,
                orderIndex: orderIndex,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required String id,
                required String name,
                Value<String?> icon = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<bool> isIncome = const Value.absent(),
                Value<bool> isTransfer = const Value.absent(),
                Value<int> orderIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion.insert(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                name: name,
                icon: icon,
                color: color,
                isIncome: isIncome,
                isTransfer: isTransfer,
                orderIndex: orderIndex,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoriesTable, CategoryEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CategoriesTable,
                    CategoryEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoriesTable,
      CategoryEntry,
      $$CategoriesTableFilterComposer,
      $$CategoriesTableOrderingComposer,
      $$CategoriesTableAnnotationComposer,
      $$CategoriesTableCreateCompanionBuilder,
      $$CategoriesTableUpdateCompanionBuilder,
      (
        CategoryEntry,
        BaseReferences<_$AppDatabase, $CategoriesTable, CategoryEntry>,
      ),
      CategoryEntry,
      PrefetchHooks Function()
    >;
typedef $$SubcategoriesTableCreateCompanionBuilder =
    SubcategoriesCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      required String id,
      required String categoryId,
      required String name,
      Value<String?> icon,
      Value<String?> color,
      Value<int> orderIndex,
      Value<int> rowid,
    });
typedef $$SubcategoriesTableUpdateCompanionBuilder =
    SubcategoriesCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      Value<String> id,
      Value<String> categoryId,
      Value<String> name,
      Value<String?> icon,
      Value<String?> color,
      Value<int> orderIndex,
      Value<int> rowid,
    });

class $$SubcategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $SubcategoriesTable> {
  $$SubcategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SubcategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $SubcategoriesTable> {
  $$SubcategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SubcategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SubcategoriesTable> {
  $$SubcategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => column,
  );
}

class $$SubcategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SubcategoriesTable,
          SubcategoryEntry,
          $$SubcategoriesTableFilterComposer,
          $$SubcategoriesTableOrderingComposer,
          $$SubcategoriesTableAnnotationComposer,
          $$SubcategoriesTableCreateCompanionBuilder,
          $$SubcategoriesTableUpdateCompanionBuilder,
          (
            SubcategoryEntry,
            BaseReferences<
              _$AppDatabase,
              $SubcategoriesTable,
              SubcategoryEntry
            >,
          ),
          SubcategoryEntry,
          PrefetchHooks Function()
        > {
  $$SubcategoriesTableTableManager(_$AppDatabase db, $SubcategoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SubcategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SubcategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SubcategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<int> orderIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubcategoriesCompanion(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                categoryId: categoryId,
                name: name,
                icon: icon,
                color: color,
                orderIndex: orderIndex,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required String id,
                required String categoryId,
                required String name,
                Value<String?> icon = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<int> orderIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubcategoriesCompanion.insert(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                categoryId: categoryId,
                name: name,
                icon: icon,
                color: color,
                orderIndex: orderIndex,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SubcategoriesTable, SubcategoryEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SubcategoriesTable,
                    SubcategoryEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SubcategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SubcategoriesTable,
      SubcategoryEntry,
      $$SubcategoriesTableFilterComposer,
      $$SubcategoriesTableOrderingComposer,
      $$SubcategoriesTableAnnotationComposer,
      $$SubcategoriesTableCreateCompanionBuilder,
      $$SubcategoriesTableUpdateCompanionBuilder,
      (
        SubcategoryEntry,
        BaseReferences<_$AppDatabase, $SubcategoriesTable, SubcategoryEntry>,
      ),
      SubcategoryEntry,
      PrefetchHooks Function()
    >;
typedef $$MonthsTableCreateCompanionBuilder = MonthsCompanion Function({
  Value<int> updatedAt,
  Value<bool> isDeleted,
  required String id,
  required String title,
  Value<double> exchangeRateUsdEur,
  Value<int> rowid,
});
typedef $$MonthsTableUpdateCompanionBuilder = MonthsCompanion Function({
  Value<int> updatedAt,
  Value<bool> isDeleted,
  Value<String> id,
  Value<String> title,
  Value<double> exchangeRateUsdEur,
  Value<int> rowid,
});

class $$MonthsTableFilterComposer
    extends Composer<_$AppDatabase, $MonthsTable> {
  $$MonthsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get exchangeRateUsdEur => $composableBuilder(
    column: $table.exchangeRateUsdEur,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MonthsTableOrderingComposer
    extends Composer<_$AppDatabase, $MonthsTable> {
  $$MonthsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get exchangeRateUsdEur => $composableBuilder(
    column: $table.exchangeRateUsdEur,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MonthsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MonthsTable> {
  $$MonthsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<double> get exchangeRateUsdEur => $composableBuilder(
    column: $table.exchangeRateUsdEur,
    builder: (column) => column,
  );
}

class $$MonthsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MonthsTable,
          MonthEntry,
          $$MonthsTableFilterComposer,
          $$MonthsTableOrderingComposer,
          $$MonthsTableAnnotationComposer,
          $$MonthsTableCreateCompanionBuilder,
          $$MonthsTableUpdateCompanionBuilder,
          (MonthEntry, BaseReferences<_$AppDatabase, $MonthsTable, MonthEntry>),
          MonthEntry,
          PrefetchHooks Function()
        > {
  $$MonthsTableTableManager(_$AppDatabase db, $MonthsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MonthsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MonthsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MonthsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<double> exchangeRateUsdEur = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MonthsCompanion(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                title: title,
                exchangeRateUsdEur: exchangeRateUsdEur,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required String id,
                required String title,
                Value<double> exchangeRateUsdEur = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MonthsCompanion.insert(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                title: title,
                exchangeRateUsdEur: exchangeRateUsdEur,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MonthsTable, MonthEntry>(table),
                  BaseReferences<_$AppDatabase, $MonthsTable, MonthEntry>(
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

typedef $$MonthsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MonthsTable,
      MonthEntry,
      $$MonthsTableFilterComposer,
      $$MonthsTableOrderingComposer,
      $$MonthsTableAnnotationComposer,
      $$MonthsTableCreateCompanionBuilder,
      $$MonthsTableUpdateCompanionBuilder,
      (MonthEntry, BaseReferences<_$AppDatabase, $MonthsTable, MonthEntry>),
      MonthEntry,
      PrefetchHooks Function()
    >;
typedef $$MonthOpeningBalancesTableCreateCompanionBuilder =
    MonthOpeningBalancesCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      required String monthId,
      required String accountName,
      required double balance,
      Value<int> rowid,
    });
typedef $$MonthOpeningBalancesTableUpdateCompanionBuilder =
    MonthOpeningBalancesCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      Value<String> monthId,
      Value<String> accountName,
      Value<double> balance,
      Value<int> rowid,
    });

class $$MonthOpeningBalancesTableFilterComposer
    extends Composer<_$AppDatabase, $MonthOpeningBalancesTable> {
  $$MonthOpeningBalancesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get monthId => $composableBuilder(
    column: $table.monthId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountName => $composableBuilder(
    column: $table.accountName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get balance => $composableBuilder(
    column: $table.balance,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MonthOpeningBalancesTableOrderingComposer
    extends Composer<_$AppDatabase, $MonthOpeningBalancesTable> {
  $$MonthOpeningBalancesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get monthId => $composableBuilder(
    column: $table.monthId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountName => $composableBuilder(
    column: $table.accountName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get balance => $composableBuilder(
    column: $table.balance,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MonthOpeningBalancesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MonthOpeningBalancesTable> {
  $$MonthOpeningBalancesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get monthId =>
      $composableBuilder(column: $table.monthId, builder: (column) => column);

  GeneratedColumn<String> get accountName => $composableBuilder(
    column: $table.accountName,
    builder: (column) => column,
  );

  GeneratedColumn<double> get balance =>
      $composableBuilder(column: $table.balance, builder: (column) => column);
}

class $$MonthOpeningBalancesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MonthOpeningBalancesTable,
          MonthOpeningBalanceEntry,
          $$MonthOpeningBalancesTableFilterComposer,
          $$MonthOpeningBalancesTableOrderingComposer,
          $$MonthOpeningBalancesTableAnnotationComposer,
          $$MonthOpeningBalancesTableCreateCompanionBuilder,
          $$MonthOpeningBalancesTableUpdateCompanionBuilder,
          (
            MonthOpeningBalanceEntry,
            BaseReferences<
              _$AppDatabase,
              $MonthOpeningBalancesTable,
              MonthOpeningBalanceEntry
            >,
          ),
          MonthOpeningBalanceEntry,
          PrefetchHooks Function()
        > {
  $$MonthOpeningBalancesTableTableManager(
    _$AppDatabase db,
    $MonthOpeningBalancesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MonthOpeningBalancesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MonthOpeningBalancesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$MonthOpeningBalancesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String> monthId = const Value.absent(),
                Value<String> accountName = const Value.absent(),
                Value<double> balance = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MonthOpeningBalancesCompanion(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                monthId: monthId,
                accountName: accountName,
                balance: balance,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required String monthId,
                required String accountName,
                required double balance,
                Value<int> rowid = const Value.absent(),
              }) => MonthOpeningBalancesCompanion.insert(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                monthId: monthId,
                accountName: accountName,
                balance: balance,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $MonthOpeningBalancesTable,
                    MonthOpeningBalanceEntry
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $MonthOpeningBalancesTable,
                    MonthOpeningBalanceEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MonthOpeningBalancesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MonthOpeningBalancesTable,
      MonthOpeningBalanceEntry,
      $$MonthOpeningBalancesTableFilterComposer,
      $$MonthOpeningBalancesTableOrderingComposer,
      $$MonthOpeningBalancesTableAnnotationComposer,
      $$MonthOpeningBalancesTableCreateCompanionBuilder,
      $$MonthOpeningBalancesTableUpdateCompanionBuilder,
      (
        MonthOpeningBalanceEntry,
        BaseReferences<
          _$AppDatabase,
          $MonthOpeningBalancesTable,
          MonthOpeningBalanceEntry
        >,
      ),
      MonthOpeningBalanceEntry,
      PrefetchHooks Function()
    >;
typedef $$TransactionsTableCreateCompanionBuilder =
    TransactionsCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      required String id,
      required String monthId,
      required String date,
      required String category,
      Value<String> subcategory,
      Value<String> note,
      required String account,
      required double amount,
      Value<String> currency,
      Value<int?> businessPercent,
      Value<bool> isTaxDeduction,
      Value<String?> taxRole,
      Value<int> rowid,
    });
typedef $$TransactionsTableUpdateCompanionBuilder =
    TransactionsCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      Value<String> id,
      Value<String> monthId,
      Value<String> date,
      Value<String> category,
      Value<String> subcategory,
      Value<String> note,
      Value<String> account,
      Value<double> amount,
      Value<String> currency,
      Value<int?> businessPercent,
      Value<bool> isTaxDeduction,
      Value<String?> taxRole,
      Value<int> rowid,
    });

class $$TransactionsTableFilterComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get monthId => $composableBuilder(
    column: $table.monthId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get account => $composableBuilder(
    column: $table.account,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get businessPercent => $composableBuilder(
    column: $table.businessPercent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isTaxDeduction => $composableBuilder(
    column: $table.isTaxDeduction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taxRole => $composableBuilder(
    column: $table.taxRole,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TransactionsTableOrderingComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get monthId => $composableBuilder(
    column: $table.monthId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get account => $composableBuilder(
    column: $table.account,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get businessPercent => $composableBuilder(
    column: $table.businessPercent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isTaxDeduction => $composableBuilder(
    column: $table.isTaxDeduction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taxRole => $composableBuilder(
    column: $table.taxRole,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TransactionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get monthId =>
      $composableBuilder(column: $table.monthId, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get account =>
      $composableBuilder(column: $table.account, builder: (column) => column);

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<int> get businessPercent => $composableBuilder(
    column: $table.businessPercent,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isTaxDeduction => $composableBuilder(
    column: $table.isTaxDeduction,
    builder: (column) => column,
  );

  GeneratedColumn<String> get taxRole =>
      $composableBuilder(column: $table.taxRole, builder: (column) => column);
}

class $$TransactionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TransactionsTable,
          TransactionEntry,
          $$TransactionsTableFilterComposer,
          $$TransactionsTableOrderingComposer,
          $$TransactionsTableAnnotationComposer,
          $$TransactionsTableCreateCompanionBuilder,
          $$TransactionsTableUpdateCompanionBuilder,
          (
            TransactionEntry,
            BaseReferences<_$AppDatabase, $TransactionsTable, TransactionEntry>,
          ),
          TransactionEntry,
          PrefetchHooks Function()
        > {
  $$TransactionsTableTableManager(_$AppDatabase db, $TransactionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransactionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransactionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransactionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> monthId = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> subcategory = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<String> account = const Value.absent(),
                Value<double> amount = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<int?> businessPercent = const Value.absent(),
                Value<bool> isTaxDeduction = const Value.absent(),
                Value<String?> taxRole = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionsCompanion(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                monthId: monthId,
                date: date,
                category: category,
                subcategory: subcategory,
                note: note,
                account: account,
                amount: amount,
                currency: currency,
                businessPercent: businessPercent,
                isTaxDeduction: isTaxDeduction,
                taxRole: taxRole,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required String id,
                required String monthId,
                required String date,
                required String category,
                Value<String> subcategory = const Value.absent(),
                Value<String> note = const Value.absent(),
                required String account,
                required double amount,
                Value<String> currency = const Value.absent(),
                Value<int?> businessPercent = const Value.absent(),
                Value<bool> isTaxDeduction = const Value.absent(),
                Value<String?> taxRole = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionsCompanion.insert(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                monthId: monthId,
                date: date,
                category: category,
                subcategory: subcategory,
                note: note,
                account: account,
                amount: amount,
                currency: currency,
                businessPercent: businessPercent,
                isTaxDeduction: isTaxDeduction,
                taxRole: taxRole,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TransactionsTable, TransactionEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $TransactionsTable,
                    TransactionEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TransactionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TransactionsTable,
      TransactionEntry,
      $$TransactionsTableFilterComposer,
      $$TransactionsTableOrderingComposer,
      $$TransactionsTableAnnotationComposer,
      $$TransactionsTableCreateCompanionBuilder,
      $$TransactionsTableUpdateCompanionBuilder,
      (
        TransactionEntry,
        BaseReferences<_$AppDatabase, $TransactionsTable, TransactionEntry>,
      ),
      TransactionEntry,
      PrefetchHooks Function()
    >;
typedef $$TransfersTableCreateCompanionBuilder = TransfersCompanion Function({
  Value<int> updatedAt,
  Value<bool> isDeleted,
  required String id,
  required String monthId,
  required String date,
  Value<String> description,
  required String fromAccount,
  required String toAccount,
  required double amount,
  Value<String> currency,
  Value<double?> toAmount,
  Value<String?> toCurrency,
  Value<int> rowid,
});
typedef $$TransfersTableUpdateCompanionBuilder = TransfersCompanion Function({
  Value<int> updatedAt,
  Value<bool> isDeleted,
  Value<String> id,
  Value<String> monthId,
  Value<String> date,
  Value<String> description,
  Value<String> fromAccount,
  Value<String> toAccount,
  Value<double> amount,
  Value<String> currency,
  Value<double?> toAmount,
  Value<String?> toCurrency,
  Value<int> rowid,
});

class $$TransfersTableFilterComposer
    extends Composer<_$AppDatabase, $TransfersTable> {
  $$TransfersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get monthId => $composableBuilder(
    column: $table.monthId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fromAccount => $composableBuilder(
    column: $table.fromAccount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get toAccount => $composableBuilder(
    column: $table.toAccount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get toAmount => $composableBuilder(
    column: $table.toAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get toCurrency => $composableBuilder(
    column: $table.toCurrency,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TransfersTableOrderingComposer
    extends Composer<_$AppDatabase, $TransfersTable> {
  $$TransfersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get monthId => $composableBuilder(
    column: $table.monthId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fromAccount => $composableBuilder(
    column: $table.fromAccount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get toAccount => $composableBuilder(
    column: $table.toAccount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get toAmount => $composableBuilder(
    column: $table.toAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get toCurrency => $composableBuilder(
    column: $table.toCurrency,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TransfersTableAnnotationComposer
    extends Composer<_$AppDatabase, $TransfersTable> {
  $$TransfersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get monthId =>
      $composableBuilder(column: $table.monthId, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fromAccount => $composableBuilder(
    column: $table.fromAccount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get toAccount =>
      $composableBuilder(column: $table.toAccount, builder: (column) => column);

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<double> get toAmount =>
      $composableBuilder(column: $table.toAmount, builder: (column) => column);

  GeneratedColumn<String> get toCurrency => $composableBuilder(
    column: $table.toCurrency,
    builder: (column) => column,
  );
}

class $$TransfersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TransfersTable,
          TransferEntry,
          $$TransfersTableFilterComposer,
          $$TransfersTableOrderingComposer,
          $$TransfersTableAnnotationComposer,
          $$TransfersTableCreateCompanionBuilder,
          $$TransfersTableUpdateCompanionBuilder,
          (
            TransferEntry,
            BaseReferences<_$AppDatabase, $TransfersTable, TransferEntry>,
          ),
          TransferEntry,
          PrefetchHooks Function()
        > {
  $$TransfersTableTableManager(_$AppDatabase db, $TransfersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransfersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransfersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransfersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> monthId = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<String> fromAccount = const Value.absent(),
                Value<String> toAccount = const Value.absent(),
                Value<double> amount = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<double?> toAmount = const Value.absent(),
                Value<String?> toCurrency = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransfersCompanion(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                monthId: monthId,
                date: date,
                description: description,
                fromAccount: fromAccount,
                toAccount: toAccount,
                amount: amount,
                currency: currency,
                toAmount: toAmount,
                toCurrency: toCurrency,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required String id,
                required String monthId,
                required String date,
                Value<String> description = const Value.absent(),
                required String fromAccount,
                required String toAccount,
                required double amount,
                Value<String> currency = const Value.absent(),
                Value<double?> toAmount = const Value.absent(),
                Value<String?> toCurrency = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransfersCompanion.insert(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                monthId: monthId,
                date: date,
                description: description,
                fromAccount: fromAccount,
                toAccount: toAccount,
                amount: amount,
                currency: currency,
                toAmount: toAmount,
                toCurrency: toCurrency,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TransfersTable, TransferEntry>(table),
                  BaseReferences<_$AppDatabase, $TransfersTable, TransferEntry>(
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

typedef $$TransfersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TransfersTable,
      TransferEntry,
      $$TransfersTableFilterComposer,
      $$TransfersTableOrderingComposer,
      $$TransfersTableAnnotationComposer,
      $$TransfersTableCreateCompanionBuilder,
      $$TransfersTableUpdateCompanionBuilder,
      (
        TransferEntry,
        BaseReferences<_$AppDatabase, $TransfersTable, TransferEntry>,
      ),
      TransferEntry,
      PrefetchHooks Function()
    >;
typedef $$TaxAllowancesTableCreateCompanionBuilder =
    TaxAllowancesCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      required String id,
      required String monthId,
      required String title,
      Value<String> unitType,
      Value<String> unitLabel,
      Value<double> quantity,
      Value<double> ratePerUnit,
      required double amount,
      Value<String> currency,
      Value<String> notes,
      Value<String?> icon,
      Value<int> rowid,
    });
typedef $$TaxAllowancesTableUpdateCompanionBuilder =
    TaxAllowancesCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      Value<String> id,
      Value<String> monthId,
      Value<String> title,
      Value<String> unitType,
      Value<String> unitLabel,
      Value<double> quantity,
      Value<double> ratePerUnit,
      Value<double> amount,
      Value<String> currency,
      Value<String> notes,
      Value<String?> icon,
      Value<int> rowid,
    });

class $$TaxAllowancesTableFilterComposer
    extends Composer<_$AppDatabase, $TaxAllowancesTable> {
  $$TaxAllowancesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get monthId => $composableBuilder(
    column: $table.monthId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unitType => $composableBuilder(
    column: $table.unitType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unitLabel => $composableBuilder(
    column: $table.unitLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get ratePerUnit => $composableBuilder(
    column: $table.ratePerUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TaxAllowancesTableOrderingComposer
    extends Composer<_$AppDatabase, $TaxAllowancesTable> {
  $$TaxAllowancesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get monthId => $composableBuilder(
    column: $table.monthId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unitType => $composableBuilder(
    column: $table.unitType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unitLabel => $composableBuilder(
    column: $table.unitLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get ratePerUnit => $composableBuilder(
    column: $table.ratePerUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TaxAllowancesTableAnnotationComposer
    extends Composer<_$AppDatabase, $TaxAllowancesTable> {
  $$TaxAllowancesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get monthId =>
      $composableBuilder(column: $table.monthId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get unitType =>
      $composableBuilder(column: $table.unitType, builder: (column) => column);

  GeneratedColumn<String> get unitLabel =>
      $composableBuilder(column: $table.unitLabel, builder: (column) => column);

  GeneratedColumn<double> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<double> get ratePerUnit => $composableBuilder(
    column: $table.ratePerUnit,
    builder: (column) => column,
  );

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);
}

class $$TaxAllowancesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TaxAllowancesTable,
          TaxAllowanceEntry,
          $$TaxAllowancesTableFilterComposer,
          $$TaxAllowancesTableOrderingComposer,
          $$TaxAllowancesTableAnnotationComposer,
          $$TaxAllowancesTableCreateCompanionBuilder,
          $$TaxAllowancesTableUpdateCompanionBuilder,
          (
            TaxAllowanceEntry,
            BaseReferences<
              _$AppDatabase,
              $TaxAllowancesTable,
              TaxAllowanceEntry
            >,
          ),
          TaxAllowanceEntry,
          PrefetchHooks Function()
        > {
  $$TaxAllowancesTableTableManager(_$AppDatabase db, $TaxAllowancesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TaxAllowancesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TaxAllowancesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TaxAllowancesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> monthId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> unitType = const Value.absent(),
                Value<String> unitLabel = const Value.absent(),
                Value<double> quantity = const Value.absent(),
                Value<double> ratePerUnit = const Value.absent(),
                Value<double> amount = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TaxAllowancesCompanion(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                monthId: monthId,
                title: title,
                unitType: unitType,
                unitLabel: unitLabel,
                quantity: quantity,
                ratePerUnit: ratePerUnit,
                amount: amount,
                currency: currency,
                notes: notes,
                icon: icon,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required String id,
                required String monthId,
                required String title,
                Value<String> unitType = const Value.absent(),
                Value<String> unitLabel = const Value.absent(),
                Value<double> quantity = const Value.absent(),
                Value<double> ratePerUnit = const Value.absent(),
                required double amount,
                Value<String> currency = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TaxAllowancesCompanion.insert(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                monthId: monthId,
                title: title,
                unitType: unitType,
                unitLabel: unitLabel,
                quantity: quantity,
                ratePerUnit: ratePerUnit,
                amount: amount,
                currency: currency,
                notes: notes,
                icon: icon,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TaxAllowancesTable, TaxAllowanceEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $TaxAllowancesTable,
                    TaxAllowanceEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TaxAllowancesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TaxAllowancesTable,
      TaxAllowanceEntry,
      $$TaxAllowancesTableFilterComposer,
      $$TaxAllowancesTableOrderingComposer,
      $$TaxAllowancesTableAnnotationComposer,
      $$TaxAllowancesTableCreateCompanionBuilder,
      $$TaxAllowancesTableUpdateCompanionBuilder,
      (
        TaxAllowanceEntry,
        BaseReferences<_$AppDatabase, $TaxAllowancesTable, TaxAllowanceEntry>,
      ),
      TaxAllowanceEntry,
      PrefetchHooks Function()
    >;
typedef $$BusinessAssetsTableCreateCompanionBuilder =
    BusinessAssetsCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      required String id,
      required String name,
      required String purchaseDate,
      required double initialCost,
      Value<String> currency,
      Value<int> usefulLifeMonths,
      Value<int> businessPercent,
      Value<double?> customMonthlyDepreciation,
      Value<String> notes,
      Value<bool> isActive,
      Value<String?> icon,
      Value<int> rowid,
    });
typedef $$BusinessAssetsTableUpdateCompanionBuilder =
    BusinessAssetsCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      Value<String> id,
      Value<String> name,
      Value<String> purchaseDate,
      Value<double> initialCost,
      Value<String> currency,
      Value<int> usefulLifeMonths,
      Value<int> businessPercent,
      Value<double?> customMonthlyDepreciation,
      Value<String> notes,
      Value<bool> isActive,
      Value<String?> icon,
      Value<int> rowid,
    });

class $$BusinessAssetsTableFilterComposer
    extends Composer<_$AppDatabase, $BusinessAssetsTable> {
  $$BusinessAssetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get purchaseDate => $composableBuilder(
    column: $table.purchaseDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get initialCost => $composableBuilder(
    column: $table.initialCost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get usefulLifeMonths => $composableBuilder(
    column: $table.usefulLifeMonths,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get businessPercent => $composableBuilder(
    column: $table.businessPercent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get customMonthlyDepreciation => $composableBuilder(
    column: $table.customMonthlyDepreciation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BusinessAssetsTableOrderingComposer
    extends Composer<_$AppDatabase, $BusinessAssetsTable> {
  $$BusinessAssetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get purchaseDate => $composableBuilder(
    column: $table.purchaseDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get initialCost => $composableBuilder(
    column: $table.initialCost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get usefulLifeMonths => $composableBuilder(
    column: $table.usefulLifeMonths,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get businessPercent => $composableBuilder(
    column: $table.businessPercent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get customMonthlyDepreciation => $composableBuilder(
    column: $table.customMonthlyDepreciation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BusinessAssetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BusinessAssetsTable> {
  $$BusinessAssetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get purchaseDate => $composableBuilder(
    column: $table.purchaseDate,
    builder: (column) => column,
  );

  GeneratedColumn<double> get initialCost => $composableBuilder(
    column: $table.initialCost,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<int> get usefulLifeMonths => $composableBuilder(
    column: $table.usefulLifeMonths,
    builder: (column) => column,
  );

  GeneratedColumn<int> get businessPercent => $composableBuilder(
    column: $table.businessPercent,
    builder: (column) => column,
  );

  GeneratedColumn<double> get customMonthlyDepreciation => $composableBuilder(
    column: $table.customMonthlyDepreciation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);
}

class $$BusinessAssetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BusinessAssetsTable,
          BusinessAssetEntry,
          $$BusinessAssetsTableFilterComposer,
          $$BusinessAssetsTableOrderingComposer,
          $$BusinessAssetsTableAnnotationComposer,
          $$BusinessAssetsTableCreateCompanionBuilder,
          $$BusinessAssetsTableUpdateCompanionBuilder,
          (
            BusinessAssetEntry,
            BaseReferences<
              _$AppDatabase,
              $BusinessAssetsTable,
              BusinessAssetEntry
            >,
          ),
          BusinessAssetEntry,
          PrefetchHooks Function()
        > {
  $$BusinessAssetsTableTableManager(
    _$AppDatabase db,
    $BusinessAssetsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BusinessAssetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BusinessAssetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BusinessAssetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> purchaseDate = const Value.absent(),
                Value<double> initialCost = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<int> usefulLifeMonths = const Value.absent(),
                Value<int> businessPercent = const Value.absent(),
                Value<double?> customMonthlyDepreciation = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BusinessAssetsCompanion(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                name: name,
                purchaseDate: purchaseDate,
                initialCost: initialCost,
                currency: currency,
                usefulLifeMonths: usefulLifeMonths,
                businessPercent: businessPercent,
                customMonthlyDepreciation: customMonthlyDepreciation,
                notes: notes,
                isActive: isActive,
                icon: icon,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required String id,
                required String name,
                required String purchaseDate,
                required double initialCost,
                Value<String> currency = const Value.absent(),
                Value<int> usefulLifeMonths = const Value.absent(),
                Value<int> businessPercent = const Value.absent(),
                Value<double?> customMonthlyDepreciation = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BusinessAssetsCompanion.insert(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                name: name,
                purchaseDate: purchaseDate,
                initialCost: initialCost,
                currency: currency,
                usefulLifeMonths: usefulLifeMonths,
                businessPercent: businessPercent,
                customMonthlyDepreciation: customMonthlyDepreciation,
                notes: notes,
                isActive: isActive,
                icon: icon,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BusinessAssetsTable, BusinessAssetEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $BusinessAssetsTable,
                    BusinessAssetEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BusinessAssetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BusinessAssetsTable,
      BusinessAssetEntry,
      $$BusinessAssetsTableFilterComposer,
      $$BusinessAssetsTableOrderingComposer,
      $$BusinessAssetsTableAnnotationComposer,
      $$BusinessAssetsTableCreateCompanionBuilder,
      $$BusinessAssetsTableUpdateCompanionBuilder,
      (
        BusinessAssetEntry,
        BaseReferences<_$AppDatabase, $BusinessAssetsTable, BusinessAssetEntry>,
      ),
      BusinessAssetEntry,
      PrefetchHooks Function()
    >;
typedef $$CustomSvgIconsTableCreateCompanionBuilder =
    CustomSvgIconsCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      required String id,
      required String name,
      Value<String> category,
      required String svgString,
      Value<String> tags,
      Value<int> rowid,
    });
typedef $$CustomSvgIconsTableUpdateCompanionBuilder =
    CustomSvgIconsCompanion Function({
      Value<int> updatedAt,
      Value<bool> isDeleted,
      Value<String> id,
      Value<String> name,
      Value<String> category,
      Value<String> svgString,
      Value<String> tags,
      Value<int> rowid,
    });

class $$CustomSvgIconsTableFilterComposer
    extends Composer<_$AppDatabase, $CustomSvgIconsTable> {
  $$CustomSvgIconsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get svgString => $composableBuilder(
    column: $table.svgString,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tags => $composableBuilder(
    column: $table.tags,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CustomSvgIconsTableOrderingComposer
    extends Composer<_$AppDatabase, $CustomSvgIconsTable> {
  $$CustomSvgIconsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get svgString => $composableBuilder(
    column: $table.svgString,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tags => $composableBuilder(
    column: $table.tags,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CustomSvgIconsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CustomSvgIconsTable> {
  $$CustomSvgIconsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get svgString =>
      $composableBuilder(column: $table.svgString, builder: (column) => column);

  GeneratedColumn<String> get tags =>
      $composableBuilder(column: $table.tags, builder: (column) => column);
}

class $$CustomSvgIconsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CustomSvgIconsTable,
          CustomSvgIconEntry,
          $$CustomSvgIconsTableFilterComposer,
          $$CustomSvgIconsTableOrderingComposer,
          $$CustomSvgIconsTableAnnotationComposer,
          $$CustomSvgIconsTableCreateCompanionBuilder,
          $$CustomSvgIconsTableUpdateCompanionBuilder,
          (
            CustomSvgIconEntry,
            BaseReferences<
              _$AppDatabase,
              $CustomSvgIconsTable,
              CustomSvgIconEntry
            >,
          ),
          CustomSvgIconEntry,
          PrefetchHooks Function()
        > {
  $$CustomSvgIconsTableTableManager(
    _$AppDatabase db,
    $CustomSvgIconsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomSvgIconsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomSvgIconsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CustomSvgIconsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> svgString = const Value.absent(),
                Value<String> tags = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomSvgIconsCompanion(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                name: name,
                category: category,
                svgString: svgString,
                tags: tags,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required String id,
                required String name,
                Value<String> category = const Value.absent(),
                required String svgString,
                Value<String> tags = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomSvgIconsCompanion.insert(
                updatedAt: updatedAt,
                isDeleted: isDeleted,
                id: id,
                name: name,
                category: category,
                svgString: svgString,
                tags: tags,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CustomSvgIconsTable, CustomSvgIconEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CustomSvgIconsTable,
                    CustomSvgIconEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CustomSvgIconsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CustomSvgIconsTable,
      CustomSvgIconEntry,
      $$CustomSvgIconsTableFilterComposer,
      $$CustomSvgIconsTableOrderingComposer,
      $$CustomSvgIconsTableAnnotationComposer,
      $$CustomSvgIconsTableCreateCompanionBuilder,
      $$CustomSvgIconsTableUpdateCompanionBuilder,
      (
        CustomSvgIconEntry,
        BaseReferences<_$AppDatabase, $CustomSvgIconsTable, CustomSvgIconEntry>,
      ),
      CustomSvgIconEntry,
      PrefetchHooks Function()
    >;
typedef $$SyncMetadataTableCreateCompanionBuilder =
    SyncMetadataCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$SyncMetadataTableUpdateCompanionBuilder =
    SyncMetadataCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$SyncMetadataTableFilterComposer
    extends Composer<_$AppDatabase, $SyncMetadataTable> {
  $$SyncMetadataTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncMetadataTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncMetadataTable> {
  $$SyncMetadataTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncMetadataTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncMetadataTable> {
  $$SyncMetadataTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SyncMetadataTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncMetadataTable,
          SyncMetadataEntry,
          $$SyncMetadataTableFilterComposer,
          $$SyncMetadataTableOrderingComposer,
          $$SyncMetadataTableAnnotationComposer,
          $$SyncMetadataTableCreateCompanionBuilder,
          $$SyncMetadataTableUpdateCompanionBuilder,
          (
            SyncMetadataEntry,
            BaseReferences<
              _$AppDatabase,
              $SyncMetadataTable,
              SyncMetadataEntry
            >,
          ),
          SyncMetadataEntry,
          PrefetchHooks Function()
        > {
  $$SyncMetadataTableTableManager(_$AppDatabase db, $SyncMetadataTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncMetadataTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncMetadataTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncMetadataTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SyncMetadataCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => SyncMetadataCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncMetadataTable, SyncMetadataEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncMetadataTable,
                    SyncMetadataEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncMetadataTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncMetadataTable,
      SyncMetadataEntry,
      $$SyncMetadataTableFilterComposer,
      $$SyncMetadataTableOrderingComposer,
      $$SyncMetadataTableAnnotationComposer,
      $$SyncMetadataTableCreateCompanionBuilder,
      $$SyncMetadataTableUpdateCompanionBuilder,
      (
        SyncMetadataEntry,
        BaseReferences<_$AppDatabase, $SyncMetadataTable, SyncMetadataEntry>,
      ),
      SyncMetadataEntry,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$AccountsTableTableManager get accounts =>
      $$AccountsTableTableManager(_db, _db.accounts);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db, _db.categories);
  $$SubcategoriesTableTableManager get subcategories =>
      $$SubcategoriesTableTableManager(_db, _db.subcategories);
  $$MonthsTableTableManager get months =>
      $$MonthsTableTableManager(_db, _db.months);
  $$MonthOpeningBalancesTableTableManager get monthOpeningBalances =>
      $$MonthOpeningBalancesTableTableManager(_db, _db.monthOpeningBalances);
  $$TransactionsTableTableManager get transactions =>
      $$TransactionsTableTableManager(_db, _db.transactions);
  $$TransfersTableTableManager get transfers =>
      $$TransfersTableTableManager(_db, _db.transfers);
  $$TaxAllowancesTableTableManager get taxAllowances =>
      $$TaxAllowancesTableTableManager(_db, _db.taxAllowances);
  $$BusinessAssetsTableTableManager get businessAssets =>
      $$BusinessAssetsTableTableManager(_db, _db.businessAssets);
  $$CustomSvgIconsTableTableManager get customSvgIcons =>
      $$CustomSvgIconsTableTableManager(_db, _db.customSvgIcons);
  $$SyncMetadataTableTableManager get syncMetadata =>
      $$SyncMetadataTableTableManager(_db, _db.syncMetadata);
}
