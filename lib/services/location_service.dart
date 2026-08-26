import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class LocationItem {
  final String city;
  final String state;
  final String? area;

  const LocationItem({
    required this.city,
    required this.state,
    this.area,
  });

  String get displayName => area != null && area!.isNotEmpty
      ? '$area, $city, $state'
      : '$city, $state';

  String get cityState => '$city, $state';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocationItem &&
          runtimeType == other.runtimeType &&
          city.toLowerCase() == other.city.toLowerCase() &&
          state.toLowerCase() == other.state.toLowerCase();

  @override
  int get hashCode => city.toLowerCase().hashCode ^ state.toLowerCase().hashCode;
}

class LocationService {
  static const List<LocationItem> popularLocations = [
    LocationItem(city: 'Hyderabad', state: 'Telangana'),
    LocationItem(city: 'Bangalore', state: 'Karnataka'),
    LocationItem(city: 'Mumbai', state: 'Maharashtra'),
    LocationItem(city: 'Delhi NCR', state: 'Delhi'),
    LocationItem(city: 'Goa', state: 'Goa'),
    LocationItem(city: 'Chennai', state: 'Tamil Nadu'),
    LocationItem(city: 'Pune', state: 'Maharashtra'),
    LocationItem(city: 'Jaipur', state: 'Rajasthan'),
    LocationItem(city: 'Kolkata', state: 'West Bengal'),
    LocationItem(city: 'Ahmedabad', state: 'Gujarat'),
    LocationItem(city: 'Kochi', state: 'Kerala'),
    LocationItem(city: 'Munnar', state: 'Kerala'),
    LocationItem(city: 'Vijayawada', state: 'Andhra Pradesh'),
    LocationItem(city: 'Visakhapatnam', state: 'Andhra Pradesh'),
    LocationItem(city: 'Warangal', state: 'Telangana'),
    LocationItem(city: 'Chandigarh', state: 'Punjab'),
    LocationItem(city: 'Lucknow', state: 'Uttar Pradesh'),
    LocationItem(city: 'Indore', state: 'Madhya Pradesh'),
    LocationItem(city: 'Udaipur', state: 'Rajasthan'),
  ];

  static const LocationItem defaultLocation = LocationItem(city: 'Hyderabad', state: 'Telangana');

  /// Detects the user's location via IP Geolocation API with timeout & fallback.
  static Future<LocationItem> detectUserLocation() async {
    try {
      final response = await http
          .get(Uri.parse('https://ipwho.is/'))
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['city'] != null && data['region'] != null) {
          final city = data['city'].toString();
          final state = data['region'].toString();
          return LocationItem(city: city, state: state);
        }
      }
    } catch (e) {
      debugPrint('[LocationService] detectUserLocation primary error: $e');
    }

    // Fallback detection endpoint
    try {
      final fallbackResponse = await http
          .get(Uri.parse('https://ipapi.co/json/'))
          .timeout(const Duration(seconds: 3));

      if (fallbackResponse.statusCode == 200) {
        final data = json.decode(fallbackResponse.body);
        if (data['city'] != null && data['region'] != null) {
          return LocationItem(
            city: data['city'].toString(),
            state: data['region'].toString(),
          );
        }
      }
    } catch (e) {
      debugPrint('[LocationService] detectUserLocation fallback error: $e');
    }

    return defaultLocation;
  }

  /// Searches for matching cities/states
  static List<LocationItem> searchLocations(String query) {
    if (query.trim().isEmpty) return popularLocations;
    final q = query.trim().toLowerCase();
    return popularLocations
        .where((loc) =>
            loc.city.toLowerCase().contains(q) ||
            loc.state.toLowerCase().contains(q) ||
            loc.displayName.toLowerCase().contains(q))
        .toList();
  }
}
