import 'package:cached_network_image/cached_network_image.dart';
import '../config/api.dart';

/// Utility class for handling image caching and cache-busting
class ImageCacheUtils {
  /// Clear cached image from CachedNetworkImage cache
  static Future<void> evictImage(String? imageUrl) async {
    if (imageUrl != null && imageUrl.isNotEmpty) {
      await CachedNetworkImage.evictFromCache(imageUrl);
    }
  }

  /// Clear multiple cached images
  static Future<void> evictImages(List<String?> imageUrls) async {
    for (final url in imageUrls) {
      await evictImage(url);
    }
  }

  /// Add cache-busting parameter to image URL
  /// Only adds timestamp to server-hosted images (from ApiConfig.baseUrl)
  /// External URLs (e.g., from unsplash.com) are not modified
  static String getCacheBustedUrl(String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty) return '';
    
    // Only add cache buster to server-hosted images
    if (imageUrl.contains(ApiConfig.baseUrl)) {
      final separator = imageUrl.contains('?') ? '&' : '?';
      return '$imageUrl${separator}v=${DateTime.now().millisecondsSinceEpoch}';
    }
    
    return imageUrl;
  }

  /// Clear all images from a list of data objects
  /// Expects each object to have an 'image' key or specified imageKey
  static Future<void> evictFromDataList(
    List<Map<String, dynamic>> dataList, {
    String imageKey = 'image',
  }) async {
    final imageUrls = dataList
        .map((item) => item[imageKey] as String?)
        .where((url) => url != null && url.isNotEmpty)
        .toList();
    
    await evictImages(imageUrls);
  }
}
