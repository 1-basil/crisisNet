import 'package:flutter/material.dart';

import '../models/alert_model.dart';

IconData alertIcon(String type) => switch (type) {
  'earthquake' => Icons.vibration_outlined,
  'flood' => Icons.water_outlined,
  'cyclone' => Icons.cyclone_outlined,
  'tsunami' => Icons.tsunami_outlined,
  'fire' => Icons.local_fire_department_outlined,
  'industrial' => Icons.factory_outlined,
  'landslide' => Icons.landslide_outlined,
  'volcano' => Icons.volcano_outlined,
  'storm' => Icons.thunderstorm_outlined,
  'heatwave' => Icons.thermostat_outlined,
  'coldwave' => Icons.ac_unit_outlined,
  'drought' => Icons.water_drop_outlined,
  'airQuality' => Icons.air_outlined,
  _ => Icons.campaign_outlined,
};

String typeLabel(String type) => switch (type) {
  'airQuality' => 'Air quality',
  'coldwave' => 'Cold wave',
  'industrial' => 'Industrial accident',
  'other' => 'Other hazard',
  _ => type[0].toUpperCase() + type.substring(1),
};

String severityLabel(String severity) => switch (severity) {
  'critical' => 'Critical',
  'high' => 'High',
  'medium' => 'Moderate',
  'low' => 'Low',
  _ => 'Information',
};

String sourceName(String? source) => switch (source) {
  AlertSources.usgs => 'USGS',
  AlertSources.gdacs => 'GDACS',
  AlertSources.openWeather => 'OpenWeather',
  AlertSources.manual => 'Authority',
  AlertSources.mesh => 'Nearby phone',
  AlertSources.test => 'Drill',
  AlertSources.meshTest => 'Mesh test',
  _ => 'Unknown',
};
