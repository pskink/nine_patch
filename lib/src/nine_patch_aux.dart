part of 'nine_patch.dart';

typedef _Range = ({int start, int length, bool flexible});
typedef _ImageRecord = ({
  ui.Image image,
  _RangeList horizontalRanges,
  _RangeList verticalRanges,
  EdgeInsets padding,
  String? debugLabel,
});
typedef _RangeTester = int Function(int numFlexibleRanges);

Widget _buildNinePatch({
  required _ImageRecord imageRecord,
  required ColorFilter? colorFilter,
  required double opacity,
  required BoxFit? fit,
  required DecorationPosition position,
  required ValueNotifier<Size> notifier,
  required Widget? child,
  required String? debugLabel,
}) {
    final painter = _NinePatchPainter(
      imageRecord: imageRecord,
      colorFilter: colorFilter,
      opacity: opacity,
      fit: fit,
      notifier: notifier,
      debugLabel: debugLabel,
    );

    final customPaint = CustomPaint(
      painter: position == DecorationPosition.background? painter : null,
      foregroundPainter: position == DecorationPosition.foreground? painter : null,
      child: Padding(
        padding: imageRecord.padding,
        child: child,
      ),
    );

    final minWidth = imageRecord.horizontalRanges.fixedLength;
    final minHeight = imageRecord.verticalRanges.fixedLength;
    // return customPaint;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: minWidth + 1,
        minHeight: minHeight + 1,
      ),
      child: customPaint,
    );
}

class _RangeList {
  _RangeList({
    required this.ranges,
  }) : flexible = ranges.where((r) => r.flexible).toList(),
       fixedLength = ranges.where((r) => !r.flexible).fold(0, (a, r) => a + r.length);

  final List<_Range> ranges;
  final List<_Range> flexible;
  final double fixedLength;

  List<double> distribute(double targetPixels) {
    final pixelCounters = <double>[0, 0];
    for (final r in ranges) {
      pixelCounters[!r.flexible? 0 : 1] += r.length;
    }
    final [fixedPixels, flexiblePixels] = pixelCounters;
    assert(targetPixels - fixedPixels > 0);

    return _distribute(targetPixels, fixedPixels, flexiblePixels);
  }

  List<double> _distribute(double totalPixels, double fixedPixels, double flexiblePixels) {
    // this will hold the final pixel values for each range.
    final distributed = <int>[];
    // this will keep track of the fractional remainders for flexible ranges.
    final remainders = <(int index, double remainder)>[];
    int i = 0;
    for (final r in ranges) {
      if (!r.flexible) {
        // fixed ranges get their exact length.
        distributed.add(r.length);
      } else {
        // flexible ranges get a proportional share of the remaining pixels.
        final ideal = (totalPixels - fixedPixels) * r.length / flexiblePixels;
        final assigned = ideal.floor();
        distributed.add(assigned);
        // store the remainder for later redistribution.
        remainders.add((i, ideal - assigned));
      }
      i++;
    }

    // calculate how many pixels are left undistributed due to flooring.
    final rest = totalPixels - distributed.reduce((a, b) => a + b);
    if (rest >= 1) {
      // sort remainders descending by their fractional part, so the largest
      // get the extra pixels first.
      remainders.sort((a, b) => b.$2.compareTo(a.$2));

      // distribute the remaining pixels to the flexible ranges with the largest remainders.
      for (final (int index, double _) in remainders.take(rest.toInt())) {
        distributed[index]++;
      }
    }

    return [
      for (final i in distributed)
        i.toDouble()
    ];
  }

  // List<double> distribute(double totalPixels) {
  //   final pixelCounters = <double>[0, 0];
  //   for (final r in ranges) {
  //     pixelCounters[!r.flexible? 0 : 1] += r.length;
  //   }
  //   final [fixedPixels, flexiblePixels] = pixelCounters;
  //   assert(totalPixels - fixedPixels > 0);

  //   return List.generate(ranges.length, (i) {
  //     final r = ranges[i];
  //     return !r.flexible? r.length.toDouble() : (totalPixels - fixedPixels) * r.length / flexiblePixels;
  //   });
  // }
}

class _NinePatchDecoder {
  _NinePatchDecoder({
    required this.imageProvider,
  });

  final ImageProvider imageProvider;

  List<_ImageRecord> processImage(ByteData data, ImageInfo imageInfo, List<Rect> rects) {
    final width = imageInfo.image.width;

    int testStretchRanges(int length) => length == 0? 1 : 0;
    int testPaddingRanges(int length) => length > 1? 2 : 0;

    final records = <_ImageRecord>[];
    int frame = 1;
    for (final rect in rects) {
      final horizontalRanges = _RangeList(
        ranges: _rangeH(data, width, rect, rect.top.toInt(), testStretchRanges, _pos('top', frame, rect))
      );
      final verticalRanges = _RangeList(
        ranges: _rangeV(data, width, rect, rect.left.toInt(), testStretchRanges, _pos('left', frame, rect))
      );
      final horizontalPaddingRanges = _rangeH(data, width, rect, rect.bottom.toInt() - 1, testPaddingRanges, _pos('bottom', frame, rect));
      final verticalPaddingRanges = _rangeV(data, width, rect, rect.right.toInt() - 1, testPaddingRanges, _pos('right', frame, rect));

      assert(horizontalRanges.flexible.isNotEmpty);
      assert(verticalRanges.flexible.isNotEmpty);
      final horizontalPaddingFlexibleRanges = horizontalPaddingRanges.where((r) => r.flexible);
      assert(horizontalPaddingFlexibleRanges.length <= 1);
      final verticalPaddingFlexibleRanges = verticalPaddingRanges.where((r) => r.flexible);
      assert(verticalPaddingFlexibleRanges.length <= 1);

      final _Range firstHorizontalPaddingRange;
      final _Range lastHorizontalPaddingRange;
      final _Range firstVerticalPaddingRange;
      final _Range lastVerticalPaddingRange;
      if (horizontalPaddingFlexibleRanges.isNotEmpty) {
        firstHorizontalPaddingRange = lastHorizontalPaddingRange = horizontalPaddingFlexibleRanges.first;
      } else {
        firstHorizontalPaddingRange = horizontalRanges.flexible.first;
        lastHorizontalPaddingRange = horizontalRanges.flexible.last;
      }
      if (verticalPaddingFlexibleRanges.isNotEmpty) {
        firstVerticalPaddingRange = lastVerticalPaddingRange = verticalPaddingFlexibleRanges.first;
      } else {
        firstVerticalPaddingRange = verticalRanges.flexible.first;
        lastVerticalPaddingRange = verticalRanges.flexible.last;
      }
      final padding = EdgeInsets.fromLTRB(
        firstHorizontalPaddingRange.start.toDouble(),
        firstVerticalPaddingRange.start.toDouble(),
        rect.width - 2 - (lastHorizontalPaddingRange.start + lastHorizontalPaddingRange.length),
        rect.height - 2 - (lastVerticalPaddingRange.start + lastVerticalPaddingRange.length),
      );

      records.add((
        image: _cropImage(imageInfo.image, rect),
        horizontalRanges: horizontalRanges,
        verticalRanges: verticalRanges,
        padding: padding,
        debugLabel: imageInfo.debugLabel,
      ));
      frame++;
    }
    imageInfo.dispose();
    return records;
  }

  ui.Image _cropImage(ui.Image image, Rect rect) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    rect = rect.deflate(1);
    canvas.drawImageRect(image, rect, Offset.zero & rect.size, Paint());
    return recorder
      .endRecording()
      .toImageSync(rect.width.toInt(), rect.height.toInt());
  }

  int _alpha(ByteData data, int width, int x, int y) {
    final byteOffset = 4 * (x + (y * width));
    return data.getUint32(byteOffset) & 0xff;
  }

  List<_Range> _rangeH(ByteData data, int width, Rect rect, int y, _RangeTester tester, String position) {
    final baseX = rect.left.toInt() + 1;
    final alphas = List.generate(rect.width.toInt() - 2, (x) => _alpha(data, width, baseX + x, y));
    return _range(alphas, tester, position);
  }

  List<_Range> _rangeV(ByteData data, int width, Rect rect, int x, _RangeTester tester, String position) {
    final baseY = rect.top.toInt() + 1;
    final alphas = List.generate(rect.height.toInt() - 2, (y) => _alpha(data, width, x, baseY + y));
    return _range(alphas, tester, position);
  }

  List<_Range> _range(List<int> alphas, _RangeTester tester, String position) {
    if (alphas.any((alpha) => 0 < alpha && alpha < 255)) {
      final suspects = alphas
        .mapIndexed((index, alpha) => (index, alpha))
        .where((record) => 0 < record.$2 && record.$2 < 255)
        .join(' ');
      throw 'found neither fully transparent nor fully opaque pixels along $position, (offset, alpha):\n$suspects';
    }
    final ranges = alphas.splitBetween((first, second) => first != second).toList();
    int start = 0;
    List<_Range> rangeRecords = [];
    for (final range in ranges) {
      rangeRecords.add((start: start, length: range.length, flexible: range[0] != 0));
      start += range.length;
    }

    int numFlexibleRanges = rangeRecords.where((r) => r.flexible).length;
    switch (tester(numFlexibleRanges)) {
      case 1:
        throw 'no opaque range along $position';
      case 2:
        final rangesStr = rangeRecords.map((r) => '${r.start}..${r.start + r.length - 1}').join(' ');
        throw 'multiple opaque ranges along $position\n${_decorate(alphas)}\nfound ranges: $rangesStr';
    }
    return rangeRecords;
  }

  String _pos(String pos, int frame, Rect rect) => 'the $pos edge of frame #$frame ($rect) of $imageProvider';

  String _decorate(List<int> alphas) => alphas.map((a) => a == 0? '○' : '●').join();
}

class _NinePatchPainter extends CustomPainter {
  _NinePatchPainter({
    required this.imageRecord,
    required this.colorFilter,
    required this.opacity,
    required this.fit,
    required this.notifier,
    this.debugLabel,
  });

  final _ImageRecord imageRecord;
  final double opacity;
  final ColorFilter? colorFilter;
  final BoxFit? fit;
  final ValueNotifier<Size> notifier;
  final String? debugLabel;

  @override
  void paint(Canvas canvas, Size size) {
    // print('paint $image');

    final image = imageRecord.image;
    final minWidth = imageRecord.horizontalRanges.fixedLength;
    final minHeight = imageRecord.verticalRanges.fixedLength;
    final widthFits = size.width > minWidth;
    final heightFits = size.height > minHeight;
    if (notifier.value != size && (!widthFits || !heightFits)) {
      notifier.value = size;
      final buffer = StringBuffer('''$debugLabel
current size is not big enough to paint the image
  current size: $size
  image: $image
reason(s):
''');
      if (!widthFits) buffer.writeln('  width does not fit because ${size.width} <= $minWidth');
      if (!heightFits) buffer.writeln('  height does not fit because ${size.height} <= $minHeight');
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: buffer.toString(),
        )
      );
    }

    final ir = imageRecord;
    if (ir.horizontalRanges.flexible.length == 1 && ir.verticalRanges.flexible.length == 1) {
      final centerSlice = widthFits && heightFits?
        Rect.fromLTWH(
          ir.horizontalRanges.flexible.first.start.toDouble(),
          ir.verticalRanges.flexible.first.start.toDouble(),
          ir.horizontalRanges.flexible.first.length.toDouble(),
          ir.verticalRanges.flexible.first.length.toDouble(),
        ) : null;
      paintImage(
        canvas: canvas,
        rect: Offset.zero & size,
        image: image,
        opacity: opacity,
        colorFilter: colorFilter,
        fit: fit,
        centerSlice: centerSlice,
      );
    } else {
      final Paint paint = Paint()
        ..color = Color.fromRGBO(0, 0, 0, clampDouble(opacity, 0.0, 1.0))
        ..colorFilter = colorFilter;
      final distributedHorizontalRanges = ir.horizontalRanges.distribute(size.width);
      final distributedVerticalRanges = ir.verticalRanges.distribute(size.height);
      double x = 0;
      double distributedX = 0;
      for (int ix = 0; ix < distributedHorizontalRanges.length; ix++) {
        double y = 0;
        double distributedY = 0;
        for (int iy = 0; iy < distributedVerticalRanges.length; iy++) {
          final src = Rect.fromLTWH(
            x,
            y,
            ir.horizontalRanges.ranges[ix].length.toDouble(),
            ir.verticalRanges.ranges[iy].length.toDouble(),
          );
          final dst = Rect.fromLTWH(
            distributedX,
            distributedY,
            distributedHorizontalRanges[ix],
            distributedVerticalRanges[iy],
          );
          canvas.drawImageRect(image, src, dst, paint);
          y += ir.verticalRanges.ranges[iy].length;
          distributedY += distributedVerticalRanges[iy];
        }
        x += ir.horizontalRanges.ranges[ix].length;
        distributedX += distributedHorizontalRanges[ix];
      }
    }
  }

  @override
  bool shouldRepaint(_NinePatchPainter oldDelegate) => true;
}

mixin _NinePatchImageProviderStateMixin<T extends StatefulWidget> on State<T> {
  ImageStream? _imageStream;
  late final decoder = _NinePatchDecoder(
    imageProvider: imageProvider,
  );

  @override
  void didChangeDependencies() {
    // debugPrintBeginFrameBanner = true;
    super.didChangeDependencies();
    // We call getImage here because createLocalImageConfiguration() needs to
    // be called again if the dependencies changed, in case the changes relate
    // to the DefaultAssetBundle, MediaQuery, etc, which that method uses.
    _getImage();
  }

  void _getImage() {
    // TODO short circuit: does it pay off?
    // final imageRecord = _lruMap[widget.imageProvider];
    // if (imageRecord != null) {
    //   setState(() {
    //     // Trigger a build whenever the image changes.
    //     _imageRecord = imageRecord;
    //   });
    //   return;
    // }

    final ImageStream? oldImageStream = _imageStream;
    _imageStream = imageProvider.resolve(createLocalImageConfiguration(context));

    if (_imageStream!.key != oldImageStream?.key) {
      // If the keys are the same, then we got the same image back, and so we don't
      // need to update the listeners. If the key changed, though, we must make sure
      // to switch our listeners to the new image stream.
      final ImageStreamListener listener = ImageStreamListener(updateImage);
      oldImageStream?.removeListener(listener);
      _imageStream!.addListener(listener);
    }
  }

  ImageProvider get imageProvider;

  bool didProviderChange(T widget, T oldWidget);

  void updateImage(ImageInfo imageInfo, bool synchronousCall);

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (didProviderChange(widget, oldWidget)) {
      _getImage();
    }
  }

  @override
  void dispose() {
    _imageStream?.removeListener(ImageStreamListener(updateImage));
    super.dispose();
  }
}

class _NinePatchBoxPainter extends BoxPainter {
  _NinePatchBoxPainter(this._decoration, super.onChanged);

  final NinePatchDecoration _decoration;
  _NinePatchDecorationImagePainter? _imagePainter;

  @override
  void dispose() {
    _imagePainter?.dispose();
    super.dispose();
  }

  @override
  void paint(ui.Canvas canvas, ui.Offset offset, ImageConfiguration configuration) {
    _imagePainter ??= _decoration.image.createPainter(_decoration.context, onChanged!);
    final Rect rect = offset & configuration.size!;
    _imagePainter!.paint(canvas, rect, configuration);
  }
}

class _NinePatchDecorationImagePainter {
  _NinePatchDecorationImagePainter(this._details, this._context, this._onChanged) {
    assert(debugMaybeDispatchCreated('painting', '_DecorationImagePainter', this));
  }

  final NinePatchDecorationImage _details;
  final BuildContext _context;
  final VoidCallback _onChanged;

  ImageStream? _imageStream;
  ImageInfo? _image;
  CustomPainter? _ninePatchPainter;
  final _notifier = ValueNotifier(Size.zero);

  void paint(
    Canvas canvas,
    Rect rect,
    ImageConfiguration configuration, {
    double blend = 1.0,
    BlendMode blendMode = BlendMode.srcOver,
  }) {
    final ImageStream newImageStream = _details.image.resolve(configuration);
    if (newImageStream.key != _imageStream?.key) {
      final ImageStreamListener listener = ImageStreamListener(
        _handleImage,
        onError: _details.onError,
      );
      _imageStream?.removeListener(listener);
      _imageStream = newImageStream;
      _imageStream!.addListener(listener);
    }
    if (_image == null) {
      return;
    }

    final cache = NinePatchCache.of(_context)?._cache ?? _cache;
    final img = _image!.image;
    final imageRecordFuture = cache.get(_details.image, ifAbsent: (k) async {
      debugPrint('processing ${_details.debugLabel ?? '<empty debug label>'}...');
      final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      final rect = Offset.zero & Size(img.width.toDouble(), img.height.toDouble());
      final decoder = _NinePatchDecoder(
        imageProvider: _details.image,
      );
      return decoder.processImage(data!, _image!, [rect]);
    });

    imageRecordFuture.then((irs) {
      if (_ninePatchPainter == null) {
        _ninePatchPainter = _NinePatchPainter(
          imageRecord: irs!.first,
          colorFilter: _details.colorFilter,
          opacity: _details.opacity,
          fit: BoxFit.none,
          notifier: _notifier,
        );
        _onChanged();
      }
    });

    if (_ninePatchPainter != null) {
      canvas
        ..save()
        ..translate(rect.left, rect.top);
      _ninePatchPainter!.paint(canvas, rect.size);
      canvas.restore();
    }
  }

  void _handleImage(ImageInfo value, bool synchronousCall) {
    if (_image == value) {
      return;
    }
    if (_image != null && _image!.isCloneOf(value)) {
      value.dispose();
      return;
    }
    _image?.dispose();
    _image = value;
    if (!synchronousCall) {
      _onChanged();
    }
  }

  void dispose() {
    assert(debugMaybeDispatchDisposed(this));
    _imageStream?.removeListener(ImageStreamListener(_handleImage, onError: _details.onError));
    _image?.dispose();
    _image = null;
  }

  @override
  String toString() {
    return '${objectRuntimeType(this, 'DecorationImagePainter')}(stream: $_imageStream, image: $_image) for $_details';
  }
}
