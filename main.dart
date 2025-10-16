import 'dart:ui';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(NumberSystemConverterApp());
}

class NumberSystemConverterApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Number System Converter',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: false),
      home: ConverterScreen(),
    );
  }
}

class ConverterScreen extends StatefulWidget {
  @override
  _ConverterScreenState createState() => _ConverterScreenState();
}

class _ConverterScreenState extends State<ConverterScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();

  String _decimal = '';
  String _binary = '';
  String _octal = '';
  String _hex = '';
  String _status = 'Enter any number, then tap its base (DEC / BIN / OCT / HEX)';
  bool _isError = false;
  int _precision = 8;

  late AnimationController _anim;
  late Animation<double> _animCurve;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 420),
    );
    _animCurve = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic);
    _anim.forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    _controller.dispose();
    super.dispose();
  }

  // Called when user taps one of the base buttons
  void _onBaseSelected(int base) {
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _status = 'Please type a number first';
        _isError = true;
        _clearResults();
      });
      return;
    }

    final normalized = raw.toUpperCase();

    if (!_isValidForBase(normalized, base)) {
      setState(() {
        _status = 'Invalid characters for base $base';
        _isError = true;
        _clearResults();
      });
      return;
    }

    try {
      final dec = _parseToDecimal(normalized, base);
      setState(() {
        _isError = false;
        _status = 'Converted from base $base';
        _decimal = _formatDecimal(dec);
        _binary = _fromDecimal(dec, 2);
        _octal = _fromDecimal(dec, 8);
        _hex = _fromDecimal(dec, 16).toUpperCase();
      });
    } catch (e) {
      setState(() {
        _status = 'Conversion error: check input';
        _isError = true;
        _clearResults();
      });
    }
  }

  void _clearResults() {
    _decimal = '';
    _binary = '';
    _octal = '';
    _hex = '';
  }

  // Validate characters according to base
  bool _isValidForBase(String s, int base) {
    String t = s;
    if (t.startsWith('-')) t = t.substring(1);
    final parts = t.split('.');
    if (parts.length > 2) return false;
    final allowed = _allowedCharsForBase(base);
    for (final part in parts) {
      for (final ch in part.split('')) {
        if (ch.isEmpty) continue;
        if (!allowed.contains(ch)) return false;
      }
    }
    return true;
  }

  Set<String> _allowedCharsForBase(int base) {
    final set = <String>{};
    for (int i = 0; i < base && i < 10; i++) set.add(i.toString());
    if (base > 10) {
      for (int i = 10; i < base; i++) {
        set.add(String.fromCharCode('A'.codeUnitAt(0) + (i - 10)));
      }
    }
    return set;
  }

  // Parse an input string in given base to decimal double (supports fractions & negative)
  double _parseToDecimal(String s, int base) {
    var str = s;
    bool negative = false;
    if (str.startsWith('-')) {
      negative = true;
      str = str.substring(1);
    }

    final parts = str.split('.');
    final intPart = parts.isNotEmpty && parts[0] != '' ? parts[0] : '0';
    final fracPart = parts.length > 1 ? parts[1] : '';

    int integer = 0;
    // integer part
    for (int i = 0; i < intPart.length; i++) {
      integer = integer * base + _charToDigit(intPart[i]);
    }

    double fraction = 0.0;
    // fractional part
    for (int i = 0; i < fracPart.length; i++) {
      final d = _charToDigit(fracPart[i]);
      fraction += d / math.pow(base, i + 1);
    }

    final result = integer + fraction;
    return negative ? -result : result;
  }

  // Convert decimal double to target base string (supports fractions up to _precision)
  String _fromDecimal(double value, int base) {
    if (value.isNaN || value.isInfinite) return 'NaN';
    bool negative = value < 0;
    value = value.abs();

    final intPart = value.floor();
    double frac = value - intPart;

    String intStr = intPart.toRadixString(base);
    if (frac == 0.0) return negative ? '-$intStr' : intStr;

    final sb = StringBuffer();
    sb.write(intStr);
    sb.write('.');

    double f = frac;
    for (int i = 0; i < _precision && f > 0.0; i++) {
      f *= base;
      final d = f.floor();
      sb.write(_digitToChar(d));
      f -= d;
    }

    final result = sb.toString();
    return negative ? '-$result' : result;
  }

  int _charToDigit(String ch) {
    if (RegExp(r'^\d$').hasMatch(ch)) return int.parse(ch);
    return ch.codeUnitAt(0) - 'A'.codeUnitAt(0) + 10;
  }

  String _digitToChar(int d) {
    if (d < 10) return d.toString();
    return String.fromCharCode('A'.codeUnitAt(0) + (d - 10));
  }

  String _formatDecimal(double v) {
    // show up to _precision decimals but trim trailing zeros
    final fixed = v.toStringAsFixed(_precision);
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  Future<void> _copyToClipboard(String label, String text) async {
    if (text.isEmpty) {
      _showSnack('Nothing to copy for $label');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    _showSnack('$label copied to clipboard');
  }

  void _showSnack(String txt) {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(txt),
      behavior: SnackBarBehavior.floating,
      duration: Duration(milliseconds: 1200),
    ));
  }

  Widget _glassyCard(String title, String value, IconData icon, VoidCallback onCopy) {
    return FadeTransition(
      opacity: _animCurve,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withOpacity(0.06)),
              ),
              child: ListTile(
                leading: Container(
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [Colors.pinkAccent, Colors.cyanAccent]),
                  ),
                  child: Icon(icon, color: Colors.white, size: 20),
                ),
                title: Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white70)),
                subtitle: SelectableText(
                  value.isEmpty ? '-' : value,
                  style: TextStyle(fontSize: 16, color: Colors.white),
                ),
                trailing: IconButton(
                  icon: Icon(Icons.copy, color: Colors.white70),
                  onPressed: onCopy,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _baseButton(String label, int base, Color a, Color b) {
    return Expanded(
      child: GestureDetector(
        onTap: () => _onBaseSelected(base),
        child: Container(
          margin: EdgeInsets.symmetric(horizontal: 6),
          padding: EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [a, b]),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0,3))],
          ),
          child: Center(child: Text(label, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // App bar with centered title
      appBar: AppBar(
        title: Text('Number System Converter'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      extendBodyBehindAppBar: true,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF12021A), Color(0xFF3A0D44)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(top: -120, left: -80, child: _blob(240, Color(0xFFFF88C3), 0.12)),
            Positioned(bottom: -140, right: -80, child: _blob(320, Color(0xFF00FFF5), 0.12)),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 18),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      SizedBox(height: 8),
                      Text(
                        'Enter any number, then tap its base',
                        style: TextStyle(color: Colors.white70),
                      ),
                      SizedBox(height: 12),
                      // Input area with glass effect
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white.withOpacity(0.06)),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.code, color: Colors.pinkAccent),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: TextField(
                                        controller: _controller,
                                        style: TextStyle(color: Colors.white),
                                        decoration: InputDecoration(
                                          hintText: 'e.g. 1010.11   or   25.75   or   1A.F',
                                          hintStyle: TextStyle(color: Colors.white38),
                                          border: InputBorder.none,
                                        ),
                                        keyboardType: TextInputType.text,
                                      ),
                                    ),
                                    IconButton(
                                      icon: Icon(Icons.clear, color: Colors.white70),
                                      onPressed: () {
                                        _controller.clear();
                                        setState(() {
                                          _clearResults();
                                          _status = 'Enter any number, then tap its base';
                                          _isError = false;
                                        });
                                      },
                                    )
                                  ],
                                ),
                                SizedBox(height: 12),
                                Row(
                                  children: [
                                    _baseButton('DEC', 10, Colors.deepPurpleAccent, Colors.pinkAccent),
                                    _baseButton('BIN', 2, Colors.teal, Colors.cyan),
                                    _baseButton('OCT', 8, Colors.orangeAccent, Colors.deepOrange),
                                    _baseButton('HEX', 16, Colors.blueAccent, Colors.purpleAccent),
                                  ],
                                )
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 14),
                      // precision slider
                      Row(
                        children: [
                          Icon(Icons.settings, color: Colors.white54, size: 18),
                          SizedBox(width: 10),
                          Expanded(
                            child: Slider(
                              value: _precision.toDouble(),
                              min: 2,
                              max: 12,
                              divisions: 10,
                              label: 'Precision: $_precision',
                              onChanged: (v) {
                                setState(() {
                                  _precision = v.round();
                                  // if we already have decimal, recompute outputs
                                  if (_decimal.isNotEmpty) {
                                    try {
                                      final decVal = double.parse(_decimal);
                                      _binary = _fromDecimal(decVal, 2);
                                      _octal = _fromDecimal(decVal, 8);
                                      _hex = _fromDecimal(decVal, 16).toUpperCase();
                                    } catch (_) {}
                                  }
                                });
                              },
                            ),
                          ),
                          SizedBox(width: 8),
                          Text('$_precision', style: TextStyle(color: Colors.white70)),
                        ],
                      ),
                      SizedBox(height: 8),
                      AnimatedSwitcher(
                        duration: Duration(milliseconds: 300),
                        child: _isError
                            ? Text(_status, key: ValueKey('err'), style: TextStyle(color: Colors.redAccent))
                            : Text(_status, key: ValueKey('ok'), style: TextStyle(color: Colors.white70)),
                      ),
                      SizedBox(height: 16),
                      // Results
                      _glassyCard('Decimal', _decimal, Icons.filter_1, () => _copyToClipboard('Decimal', _decimal)),
                      _glassyCard('Binary', _binary, Icons.memory, () => _copyToClipboard('Binary', _binary)),
                      _glassyCard('Octal', _octal, Icons.calculate, () => _copyToClipboard('Octal', _octal)),
                      _glassyCard('Hexadecimal', _hex, Icons.hexagon, () => _copyToClipboard('Hexadecimal', _hex)),
                      SizedBox(height: 20),
                      Center(child: Text('Built with ♥ — Number System Converter', style: TextStyle(color: Colors.white38))),
                      SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _blob(double size, Color color, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color.withOpacity(opacity), Colors.transparent]),
      ),
    );
  }
}
