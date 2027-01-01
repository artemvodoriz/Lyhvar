part of 'sqlite_budget_repository.dart';

/// Business assets, business report sync, and custom SVG icon storage.
mixin _SqliteAssetsIconsMixin on _SqliteBudgetRepositoryBase {
  @override
  Future<List<BusinessAsset>> loadAssets() async {
    final rows = await (db.select(db.businessAssets)..where((t) => t.isDeleted.equals(false))).get();
    return rows
        .map((r) => BusinessAsset(
              id: r.id,
              name: r.name,
              purchaseDate: r.purchaseDate,
              initialCost: r.initialCost,
              currency: r.currency,
              usefulLifeMonths: r.usefulLifeMonths,
              businessPercent: r.businessPercent,
              customMonthlyDepreciation: r.customMonthlyDepreciation,
              notes: r.notes,
              isActive: r.isActive,
              icon: r.icon,
            ))
        .toList();
  }

  @override
  Future<void> saveAssets(List<BusinessAsset> assets) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      final existing = await (db.select(db.businessAssets)..where((t) => t.isDeleted.equals(false))).get();
      final incomingIds = assets.map((a) => a.id).toSet();

      for (final ex in existing) {
        if (!incomingIds.contains(ex.id)) {
          await (db.update(db.businessAssets)..where((t) => t.id.equals(ex.id))).write(
            BusinessAssetsCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }

      for (final a in assets) {
        await db.into(db.businessAssets).insertOnConflictUpdate(
              BusinessAssetsCompanion.insert(
                id: a.id,
                name: a.name,
                purchaseDate: a.purchaseDate,
                initialCost: a.initialCost,
                currency: Value(a.currency),
                usefulLifeMonths: Value(a.usefulLifeMonths),
                businessPercent: Value(a.businessPercent),
                customMonthlyDepreciation: Value(a.customMonthlyDepreciation),
                notes: Value(a.notes),
                isActive: Value(a.isActive),
                icon: Value(a.icon),
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }
    });
    notifyDataMutation();
  }

  @override
  Future<void> addAsset(BusinessAsset asset) async {
    final assets = List<BusinessAsset>.from(await loadAssets());
    final index = assets.indexWhere((a) => a.id == asset.id);
    if (index >= 0) {
      assets[index] = asset;
    } else {
      assets.add(asset);
    }
    await saveAssets(assets);
  }

  @override
  Future<void> deleteAsset(String assetId) async {
    final assets = List<BusinessAsset>.from(await loadAssets());
    assets.removeWhere((a) => a.id == assetId);
    await saveAssets(assets);
  }

  @override
  Future<void> syncBusinessReport(String monthId) async {
    // In SQLite mode, all business operations and assets are stored directly in SQLite tables.
    // Companion business/YYYY-MM.md files are only written during explicit Markdown export.
  }

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async {
    final rows = await (db.select(db.customSvgIcons)..where((t) => t.isDeleted.equals(false))).get();
    return rows.map((r) {
      List<String> tags = [];
      try {
        final decoded = jsonDecode(r.tags);
        if (decoded is List) {
          tags = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
      return CustomSvgIcon(
        id: r.id,
        name: r.name,
        category: r.category,
        svgString: r.svgString,
        tags: tags,
      );
    }).toList();
  }

  @override
  Future<void> saveCustomIcons(List<CustomSvgIcon> icons) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      final existing = await (db.select(db.customSvgIcons)..where((t) => t.isDeleted.equals(false))).get();
      final incomingIds = icons.map((i) => i.id).toSet();

      for (final ex in existing) {
        if (!incomingIds.contains(ex.id)) {
          await (db.update(db.customSvgIcons)..where((t) => t.id.equals(ex.id))).write(
            CustomSvgIconsCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }

      for (final icon in icons) {
        await db.into(db.customSvgIcons).insertOnConflictUpdate(
              CustomSvgIconsCompanion.insert(
                id: icon.id,
                name: icon.name,
                category: Value(icon.category),
                svgString: icon.svgString,
                tags: Value(jsonEncode(icon.tags)),
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }
    });
    notifyDataMutation();
  }

  @override
  Future<String?> fetchSvgFromAddress(String address) async {
    final clean = address.trim();
    if (clean.isEmpty) return null;

    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      try {
        final response = await http.get(Uri.parse(clean));
        if (response.statusCode == 200) {
          final body = response.body.trim();
          if (body.contains('<svg')) return body;
        }
      } catch (_) {}
    } else {
      try {
        final file = File(clean);
        if (await file.exists()) {
          final content = await file.readAsString();
          if (content.contains('<svg')) return content;
        }
      } catch (_) {}
    }
    return null;
  }

}
