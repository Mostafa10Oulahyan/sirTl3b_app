import 'package:flutter/foundation.dart';

class NavRoute {
  final String name;
  final Map<String, dynamic> params;

  const NavRoute(this.name, [this.params = const {}]);
}

class NavStack extends ChangeNotifier {
  NavStack(NavRoute initial) : _stack = [initial];

  List<NavRoute> _stack;

  List<NavRoute> get stack => _stack;
  NavRoute get top => _stack.last;
  int get depth => _stack.length;

  void push(String name, [Map<String, dynamic> params = const {}]) {
    _stack = [..._stack, NavRoute(name, params)];
    notifyListeners();
  }

  bool pop() {
    if (_stack.length <= 1) return false;
    _stack = _stack.sublist(0, _stack.length - 1);
    notifyListeners();
    return true;
  }

  void replace(String name, [Map<String, dynamic> params = const {}]) {
    _stack = [..._stack.sublist(0, _stack.length - 1), NavRoute(name, params)];
    notifyListeners();
  }

  void reset(String name, [Map<String, dynamic> params = const {}]) {
    _stack = [NavRoute(name, params)];
    notifyListeners();
  }
}
