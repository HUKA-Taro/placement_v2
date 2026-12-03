import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

class LoadingPage extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.transparent,
      child: Center(
        child: SpinKitChasingDots(
          color: Theme.of(context).colorScheme.primary,
          size: 50.0,
        )
      ),
    );
  }
}
