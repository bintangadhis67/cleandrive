import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../widgets/widgets.dart';

const _soft = Color(0xB3F7F1E7); // krem pudar untuk teks pendukung di atas foto

// ---------- LOGIN / REGISTER ----------
// Halaman perkenalan (onboarding) sudah dihapus. Login/Daftar memakai background foto.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _key = GlobalKey<FormState>();
  final _name = TextEditingController(), _email = TextEditingController(), _pass = TextEditingController();
  final _phone = TextEditingController(), _confirm = TextEditingController();
  bool _agree = false;
  bool _register = false;
  bool _hidePass = true;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _phone.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _nameRule(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Wajib diisi';
    if (t.length < 3) return 'Nama minimal 3 karakter';
    return null;
  }

  String? _emailRule(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Wajib diisi';
    if (!RegExp(r'^[\w.+\-]+@[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*\.[A-Za-z]{2,}$').hasMatch(t)) {
      return 'Format email tidak valid, contoh: nama@email.com';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_key.currentState!.validate()) {
      toast(context, 'Periksa kembali isian yang bertanda merah.', error: true);
      return;
    }
    if (_register && !_agree) {
      toast(context, 'Setujui syarat dan ketentuan untuk mendaftar.', error: true);
      return;
    }
    setState(() => _busy = true);
    await guard(context, () => _register
        ? app.register(_name.text.trim(), _email.text.trim(), _phone.text.trim(), _pass.text)
        : app.login(_email.text.trim(), _pass.text));
    if (mounted) setState(() => _busy = false);
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 14),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: Colors.white)),
      );

  Widget _social(IconData icon) => InkWell(
        customBorder: const CircleBorder(),
        onTap: () => toast(context, 'Masuk dengan akun sosial belum tersedia di versi ini.'),
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white12, border: Border.all(color: Colors.white38)),
          child: Icon(icon, color: Colors.white),
        ),
      );

  /// Latar belakang foto + lapisan gelap tipis agar tulisan tetap terbaca.
  Widget _background() => Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: kNavyDark),
        Image.asset(
          'assets/images/auth_bg.jpg',
          fit: BoxFit.cover, // memenuhi layar di HP, Chrome, maupun laptop
          alignment: Alignment.centerRight, // mobil tetap terlihat saat layar sempit (HP)
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [kNavyDark.withValues(alpha: 0.62), kNavyDark.withValues(alpha: 0.40), kNavyDark.withValues(alpha: 0.78)],
            ),
          ),
        ),
      ]);

  /// Tema khusus formulir: tanpa kotak putih, isian transparan bergaris putih tipis.
  ThemeData _formTheme() {
    OutlineInputBorder b(Color c, [double w = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));
    const err = Color(0xFFFF8A80);
    return Theme.of(context).copyWith(
      textSelectionTheme: const TextSelectionThemeData(cursorColor: Colors.white, selectionColor: Colors.white24),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: Colors.white, textStyle: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.10),
        hintStyle: const TextStyle(color: Colors.white60),
        errorMaxLines: 2,
        errorStyle: const TextStyle(
          color: err,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          shadows: [Shadow(color: Colors.black87, blurRadius: 6)],
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: b(Colors.white38),
        enabledBorder: b(Colors.white38),
        focusedBorder: b(Colors.white, 2),
        errorBorder: b(err),
        focusedErrorBorder: b(err, 2),
      ),
    );
  }

  Widget _form(bool compact) => Theme(
        data: _formTheme(),
        child: Form(
        key: _key,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_register ? 'Buat Akun' : 'Selamat Datang!',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 4),
          Text(_register ? 'Daftar dan nikmati layanan CleanDrive' : 'Masuk untuk melanjutkan',
              style: const TextStyle(color: _soft)),
          if (_register) ...[
            _label('Nama Lengkap'),
            TextFormField(
              style: const TextStyle(color: Colors.white),
              controller: _name,
              validator: _nameRule,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Masukkan nama lengkap'),
            ),
          ],
          _label('Email'),
          TextFormField(
            style: const TextStyle(color: Colors.white),
            controller: _email,
            validator: _emailRule,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'Masukkan email'),
          ),
          if (_register) ...[
            _label('Nomor HP'),
            TextFormField(
              style: const TextStyle(color: Colors.white),
              controller: _phone,
              keyboardType: TextInputType.phone,
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return 'Wajib diisi';
                if (!RegExp(r'^(\+62|62|0)8[0-9]{7,12}$').hasMatch(t)) return 'Nomor HP tidak valid, contoh: 081234567890';
                return null;
              },
              decoration: const InputDecoration(hintText: 'mis. 081234567890'),
            ),
          ],
          _label('Password'),
          TextFormField(
            style: const TextStyle(color: Colors.white),
            controller: _pass,
            validator: (v) => (v ?? '').length < 6 ? 'Minimal 6 karakter' : null,
            obscureText: _hidePass,
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: _register ? 'Buat password' : 'Masukkan password',
              suffixIcon: IconButton(
                icon: Icon(_hidePass ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.white70),
                onPressed: () => setState(() => _hidePass = !_hidePass),
              ),
            ),
          ),
          if (_register) ...[
            _label('Konfirmasi Password'),
            TextFormField(
              style: const TextStyle(color: Colors.white),
              controller: _confirm,
              obscureText: _hidePass,
              validator: (v) => v != _pass.text ? 'Konfirmasi password tidak sama' : null,
              decoration: const InputDecoration(hintText: 'Ulangi password'),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () => setState(() => _agree = !_agree),
              child: Row(children: [
                Checkbox(
                  value: _agree,
                  activeColor: kRed,
                  side: const BorderSide(color: Colors.white70),
                  onChanged: (v) => setState(() => _agree = v ?? false),
                ),
                const Expanded(
                  child: Text('Saya menyetujui syarat dan ketentuan CleanDrive', style: TextStyle(color: _soft, fontSize: 12.5)),
                ),
              ]),
            ),
          ],
          if (!_register)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => toast(context, 'Reset password belum tersedia. Hubungi admin CleanDrive.'),
                child: const Text('Lupa password?', style: TextStyle(fontSize: 13)),
              ),
            )
          else
            const SizedBox(height: 6),
          RedButton(_register ? 'Daftar' : 'Masuk', busy: _busy, onPressed: _submit),
          if (!_register) ...[
            const SizedBox(height: 18),
            const Center(child: Text('atau masuk dengan', style: TextStyle(color: _soft, fontSize: 12.5))),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _social(Icons.g_mobiledata_rounded),
              const SizedBox(width: 16),
              _social(Icons.apple),
            ]),
          ],
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: () => setState(() => _register = !_register),
              child: Text.rich(TextSpan(children: [
                TextSpan(
                    text: _register ? 'Sudah punya akun? ' : 'Belum punya akun? ',
                    style: const TextStyle(color: _soft, fontWeight: FontWeight.w500)),
                TextSpan(text: _register ? 'Masuk' : 'Daftar', style: const TextStyle(fontWeight: FontWeight.w800)),
              ])),
            ),
          ),
        ]),
      ));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kNavyDark,
        body: Stack(fit: StackFit.expand, children: [
          _background(),
          SafeArea(
            child: LayoutBuilder(builder: (context, cons) {
              final wide = cons.maxWidth >= 900; // laptop / Chrome lebar
              final short = cons.maxHeight < 640; // HP layar pendek / mode landscape
              final logoH = short ? 70.0 : (wide ? 130.0 : 100.0);
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: wide ? 56 : 20, vertical: 20),
                child: ConstrainedBox(
                  // minHeight membuat isi tetap di tengah layar, tetap bisa digulir saat keyboard muncul.
                  constraints: BoxConstraints(minHeight: cons.maxHeight - 40),
                  child: Align(
                    // Form selalu di tengah layar (HP, Chrome, laptop).
                    alignment: Alignment.center,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                        // Logo transparan langsung di atas foto (tanpa kotak putih).
                        Center(child: Image.asset('assets/images/logo_transparent.png', height: logoH, fit: BoxFit.contain)),
                        SizedBox(height: short ? 12 : 20),
                        // Kotak putih dihapus: formulir langsung di atas foto (transparan).
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                          child: _form(short),
                        ),
                      ]),
                    ),
                  ),
                ),
              );
            }),
          ),
        ]),
      );
}