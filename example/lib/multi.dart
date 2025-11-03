// ignore_for_file: use_key_in_widget_constructors

import 'package:flutter/material.dart';

import 'package:nine_patch/nine_patch.dart';

class Multi extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SingleChildScrollView(
        child: Center(
          child: Column(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 200),
                child: const NinePatch(
                  imageProvider: AssetImage('images/multi.webp'),
                  child: Center(
                    child: Text('this background is a single webp image that contains two horizontal stretch areas'),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 128),
                child: NinePatch(
                  colorFilter: ColorFilter.mode(Colors.lightGreenAccent.shade400, BlendMode.modulate),
                  imageProvider: const AssetImage('images/multi.webp'),
                  child: const Center(
                    child: Text('Incididunt aliquip elit non laboris aliquip do irure non non sint reprehenderit et exercitation elit.'),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 225),
                child: Container(
                  decoration: NinePatchDecoration(
                    image: const NinePatchDecorationImage(
                      image: AssetImage('images/multi.webp')
                    ),
                    context: context,
                    padding: const EdgeInsets.only(top: 8) + const EdgeInsets.all(10),
                  ),
                  child: const Center(
                    child: Text.rich(TextSpan(
                      children: [
                        TextSpan(text: 'this is a simple '),
                        TextSpan(text: 'Container ', style: TextStyle(fontWeight: FontWeight.bold)),
                        TextSpan(text: 'using '),
                        TextSpan(text: 'NinePatchDecoration', style: TextStyle(fontWeight: FontWeight.bold)),
                        TextSpan(text: ', note that you have to provide the content padding since it cannot be synchronously read from the '),
                        TextSpan(text: 'ImageProvider', style: TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    )),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
