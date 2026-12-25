import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';

import '../theme/app_theme.dart';

/// Side of the world at zoom 0, in pixels.
const _world = 256.0;

double _x(double longitude) => (longitude + 180) / 360 * _world;
double _y(double latitude) {
  final phi = latitude * pi / 180;
  return (1 - log(tan(pi / 4 + phi / 2)) / pi) / 2 * _world;
}

class _Shape {
  final Path path;
  final Rect bounds;
  _Shape(this.path) : bounds = path.getBounds();
}

typedef _Place = ({String name, Offset at, double fromZoom});

/// Coastlines, water and towns that ship with the app, so the map is there
/// when the network is not. Made by `tool/make_map.py`.
class BaseMapData {
  final List<_Shape> _land, _lakes, _rivers;
  final List<_Place> _places;

  BaseMapData._(this._land, this._lakes, this._rivers, this._places);

  static Future<BaseMapData>? _loading;
  static BaseMapData? _loaded;

  static Future<BaseMapData> load() => _loading ??= () async {
    final bytes = await rootBundle.load('assets/map.json');
    final json =
        jsonDecode(utf8.decode(bytes.buffer.asUint8List()))
            as Map<String, dynamic>;
    rootBundle.evict('assets/map.json');
    final scale = (json['scale'] as num).toDouble();

    List<_Shape> shapes(String key, {required bool closed}) => [
      for (final rings in json[key] as List)
        _Shape(_path(rings as List, scale, closed: closed)),
    ];
    return _loaded = BaseMapData._(
      shapes('land', closed: true),
      shapes('lakes', closed: true),
      shapes('rivers', closed: false),
      [
        for (final p in json['places'] as List)
          (
            name: p[0] as String,
            at: Offset(_x(p[1] / scale), _y(p[2] / scale)),
            fromZoom: (p[3] as num).toDouble(),
          ),
      ],
    );
  }();

  static Path _path(List rings, double scale, {required bool closed}) {
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final ring in rings.cast<List>()) {
      var lon = 0, lat = 0;
      for (var i = 0; i < ring.length; i += 2) {
        lon += ring[i] as int;
        lat += ring[i + 1] as int;
        final x = _x(lon / scale), y = _y(lat / scale);
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      if (closed) path.close();
    }
    return path;
  }
}

/// The bottom layer of a [FlutterMap].
class BaseMapLayer extends StatefulWidget {
  const BaseMapLayer({super.key});

  @override
  State<BaseMapLayer> createState() => _BaseMapLayerState();
}

class _BaseMapLayerState extends State<BaseMapLayer> {
  final _labels = <String, TextPainter>{};
  BaseMapData? _data = BaseMapData._loaded;

  @override
  void initState() {
    super.initState();
    if (_data != null) return;
    BaseMapData.load().then((data) {
      if (mounted) setState(() => _data = data);
    }, onError: (Object e) => debugPrint('Base map unavailable: $e'));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clearLabels(); // The theme or text size may have changed.
  }

  @override
  void dispose() {
    _clearLabels();
    super.dispose();
  }

  void _clearLabels() {
    for (final label in _labels.values) {
      label.dispose();
    }
    _labels.clear();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    final c = context.colors;
    final style = context.text.labelMedium!.copyWith(color: c.muted);
    final scaler = MediaQuery.textScalerOf(context);
    return CustomPaint(
      size: Size.infinite,
      painter: _BaseMapPainter(
        data: data,
        camera: MapCamera.of(context),
        colors: c,
        label: (name) => _labels[name] ??= TextPainter(
          text: TextSpan(text: name, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout(),
      ),
    );
  }
}

class _BaseMapPainter extends CustomPainter {
  final BaseMapData data;
  final MapCamera camera;
  final CrisisColors colors;
  final TextPainter Function(String name) label;

  _BaseMapPainter({
    required this.data,
    required this.camera,
    required this.colors,
    required this.label,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = pow(2, camera.zoom).toDouble();
    final origin = Offset(
      camera.pixelOrigin.x.toDouble(),
      camera.pixelOrigin.y.toDouble(),
    );
    final view = (origin / scale) & (size / scale);
    canvas
      ..clipRect(Offset.zero & size)
      ..save()
      ..translate(-origin.dx, -origin.dy)
      ..scale(scale);

    void draw(List<_Shape> shapes, Paint paint) {
      for (final shape in shapes) {
        if (shape.bounds.overlaps(view)) canvas.drawPath(shape.path, paint);
      }
    }

    final coast = Paint()
      ..color = colors.muted.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 / scale;
    draw(data._land, Paint()..color = colors.surface);
    draw(data._land, coast);
    if (camera.zoom >= 4) {
      draw(
        data._rivers,
        Paint()
          ..color = colors.info.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 / scale,
      );
    }
    if (camera.zoom >= 3) {
      draw(data._lakes, Paint()..color = colors.raised);
      draw(data._lakes, coast);
    }
    canvas.restore();
    _paintPlaces(canvas, size, scale, origin, view);
  }

  void _paintPlaces(
    Canvas canvas,
    Size size,
    double scale,
    Offset origin,
    Rect view,
  ) {
    final dot = Paint()..color = colors.muted;
    final taken = <Rect>[];
    for (final place in data._places) {
      // Sorted by this, so nothing after it will show either.
      if (place.fromZoom > camera.zoom + 0.5 || taken.length > 60) break;
      if (!view.contains(place.at)) continue;
      final at = place.at * scale - origin;
      final text = label(place.name);
      final box = Rect.fromLTWH(
        at.dx - 3,
        at.dy - text.height / 2,
        text.width + 9,
        text.height,
      );
      if (box.right > size.width || taken.any(box.inflate(6).overlaps)) {
        continue;
      }
      taken.add(box);
      canvas.drawCircle(at, 2, dot);
      text.paint(canvas, Offset(at.dx + 6, box.top));
    }
  }

  @override
  bool shouldRepaint(_BaseMapPainter old) =>
      old.camera != camera || old.colors != colors || old.data != data;
}
