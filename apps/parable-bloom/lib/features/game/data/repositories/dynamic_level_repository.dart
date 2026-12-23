import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';

import '../../../../core/config/environment_config.dart';
import '../../../../core/services/logger_service.dart';
import '../../domain/entities/level_data.dart';
import '../../domain/repositories/level_repository.dart';

/// Resilient, offline-first implementation of [LevelRepository].
/// Combines local assets, local Hive database cache, and Cloud Firestore.
class DynamicLevelRepository implements LevelRepository {
  final FirebaseFirestore? _firestore;
  final Map<String, String> _localMappings;
  final Box _cacheBox;
  final Map<String, LevelData> _memoryCache = {};

  /// [firestore] is omitted in screenshot mode, where Firebase is disabled
  /// and every captured level is served from bundled assets.
  DynamicLevelRepository({
    FirebaseFirestore? firestore,
    required Map<String, String> localMappings,
    required Box cacheBox,
  })  : _firestore = firestore,
        _localMappings = localMappings,
        _cacheBox = cacheBox;

  @override
  Future<LevelData> getLevel(String levelId) async {
    // 0. Check in-memory cache first
    if (_memoryCache.containsKey(levelId)) {
      LoggerService.debug(
        'Memory cache hit for $levelId',
        tag: 'DynamicLevelRepository',
      );
      return _memoryCache[levelId]!;
    }

    LoggerService.info(
      'Retrieving level data for $levelId',
      tag: 'DynamicLevelRepository',
    );

    // 1. Check local assets mappings first
    if (_localMappings.containsKey(levelId)) {
      final file = _localMappings[levelId]!;
      final assetPath = 'assets/$file';
      LoggerService.debug(
        'Level found in local mappings. Loading asset: $assetPath',
        tag: 'DynamicLevelRepository',
      );
      try {
        final levelJson = await rootBundle.loadString(assetPath);
        final jsonMap = json.decode(levelJson) as Map<String, dynamic>;
        final levelData = LevelData.fromJson(jsonMap, idOverride: levelId);
        _memoryCache[levelId] = levelData;
        return levelData;
      } catch (e, stack) {
        // An OTA mapping can point to an asset absent from this build.
        LoggerService.warn(
          "Cannot load $assetPath, checking Hive and Firestore for $levelId",
          error: e,
          stackTrace: stack,
          tag: "DynamicLevelRepository",
        );
      }
    }

    // 2. Check local Hive cache for previously fetched dynamic levels
    final cacheKey = 'cached_level_$levelId';
    if (_cacheBox.containsKey(cacheKey)) {
      LoggerService.debug(
        'Level found in local cache. Key: $cacheKey',
        tag: 'DynamicLevelRepository',
      );
      try {
        final cachedJsonStr = _cacheBox.get(cacheKey) as String;
        final jsonMap = json.decode(cachedJsonStr) as Map<String, dynamic>;
        final levelData = LevelData.fromJson(jsonMap, idOverride: levelId);
        _memoryCache[levelId] = levelData;
        return levelData;
      } catch (e, stack) {
        LoggerService.error(
          'Failed to load cached level from Hive box for key $cacheKey',
          error: e,
          stackTrace: stack,
          tag: 'DynamicLevelRepository',
        );
        // Fall through to Firestore fetch if cache load fails
      }
    }

    // 3. Fetch from Cloud Firestore on cache miss
    final firestore = _firestore;
    if (firestore == null) {
      throw Exception(
        'Level $levelId is not in local assets or cache, and Firestore is unavailable',
      );
    }

    final collection = EnvironmentConfig.getLevelsCollection();
    LoggerService.info(
      'Cache miss. Fetching $levelId from Firestore collection: $collection',
      tag: 'DynamicLevelRepository',
    );

    try {
      final doc = await firestore.collection(collection).doc(levelId).get();
      if (!doc.exists) {
        LoggerService.error(
          'Level $levelId not found in Firestore collection $collection',
          tag: 'DynamicLevelRepository',
        );
        throw Exception('Level data not found in cloud storage: $levelId');
      }

      final data = doc.data();
      if (data == null) {
        throw Exception('Empty document data for level: $levelId');
      }

      // Convert double or numeric values in coordinates to integer if needed,
      // Firestore sometimes deserializes them differently than standard JSON.
      // But standard Map parsing inside LevelData.fromJson handles most fields.
      final levelData = LevelData.fromJson(data, idOverride: levelId);

      // Save to local Hive cache box for future offline use
      final jsonStr = json.encode(data);
      await _cacheBox.put(cacheKey, jsonStr);
      LoggerService.debug(
        'Successfully cached dynamic level $levelId to Hive cache',
        tag: 'DynamicLevelRepository',
      );

      _memoryCache[levelId] = levelData;
      return levelData;
    } catch (e, stack) {
      LoggerService.error(
        'Failed to fetch dynamic level $levelId from Firestore or write to cache',
        error: e,
        stackTrace: stack,
        tag: 'DynamicLevelRepository',
      );
      throw Exception('Failed to load dynamic level data for $levelId: $e');
    }
  }
}
