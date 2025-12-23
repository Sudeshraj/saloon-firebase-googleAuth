import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_application_1/screens/authantication/models/user.dart';
import 'package:flutter_application_1/screens/authantication/services/registration_service.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';

class EmailScreen extends StatefulWidget {
  final void Function(String) onNext;
  final PageController controller;
  final List<String> role;

  const EmailScreen({
    super.key,
    required this.onNext,
    required this.controller,
    required this.role,
  });

  @override
  State<EmailScreen> createState() => _EmailScreenState();
}

class _EmailScreenState extends State<EmailScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _emailController = TextEditingController();

  String? _emailError;
  bool _isValid = false;
  bool _loading = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    );

    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutBack),
    );

    _animationController.forward();
    _emailController.addListener(_validateEmail);
  }

  bool _isValidEmail(String value) {
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    return emailRegex.hasMatch(value);
  }

  void _validateEmail() {
    final input = _emailController.text.trim();

    setState(() {
      if (input.isEmpty) {
        _emailError = 'Enter your email address';
      } else if (!_isValidEmail(input)) {
        _emailError = 'Invalid email format';
      } else {
        _emailError = null;
      }
      _isValid = _emailError == null;
    });
  }

  // 🔹 Google Sign Up
  Future<void> _signUpWithGoogle() async {
    try {
      setState(() => _loading = true);

      final googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) return;

      final googleAuth = await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );

      // await _saveUser(userCredential.user!, "google");
      if (!mounted) return;
      await saveSocialUser(
        context: context,
        firebaseUser: userCredential.user!,
        roles: widget.role,
        provider: 'google',
      );
    } on FirebaseException catch (e, s) {
      debugPrint("🔥 Firestore error code: ${e.code}");
      debugPrint("🔥 Firestore message: ${e.message}");
      debugPrint("📌 Stacktrace: $s");
    } catch (e, s) {
      debugPrint("❌ Google Sign-In Failed");
      debugPrint("Error: $e");
      debugPrint("Stacktrace: $s");

      if (!mounted) return;
      _showError("Google sign-up failed");
    } finally {
      setState(() => _loading = false);
    }
  }

  // 🔹 Facebook Sign Up
  Future<void> _signUpWithFacebook() async {
    try {
      setState(() => _loading = true);

      final result = await FacebookAuth.instance.login();

      if (result.status != LoginStatus.success) {
        _showError("Facebook login cancelled");
        return;
      }

      final accessToken = result.accessToken;
      if (accessToken == null) {
        _showError("Facebook access token missing");
        return;
      }

      final credential = FacebookAuthProvider.credential(
        accessToken.tokenString, // ✅ FIX HERE
      );

      final userCredential = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );

      // await saveSocialUser(userCredential.user!, "facebook");
      if (!mounted) return;
      await saveSocialUser(
        context: context,
        firebaseUser: userCredential.user!,
        roles: widget.role,
        provider: 'facebook',
      );
    } catch (e) {
      _showError("Facebook sign-up failed");
    } finally {
      setState(() => _loading = false);
    }
  }

  // 🔹 Save User to Firestore
  Future<void> _saveUser(User user, String provider) async {
    await FirebaseFirestore.instance.collection("users").doc(user.uid).set({
      "uid": user.uid,
      "email": user.email,
      "name": user.displayName ?? "",
      "photo": user.photoURL ?? "",
      "provider": provider,
      "createdAt": FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _socialButton({
    required String text,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _loading ? null : onTap,
        icon: Icon(icon, size: 22, color: Colors.white),
        label: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.white24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8), // same as TextField
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bool isWeb = size.width > 700;
    final double maxWidth = isWeb ? 480 : double.infinity;

    return Scaffold(
      backgroundColor: const Color(0xFF0F1820),
      body: SafeArea(
        child: Center(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Container(
                  height: size.height - 40,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 20,
                  ),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 🔙 Back
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                        ),
                        onPressed: () {
                          widget.controller.previousPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.ease,
                          );
                        },
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        "What’s your email address?",
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),

                      const SizedBox(height: 12),

                      const Text(
                        "Enter your valid email so we can send verification and updates.",
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.white70,
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 32),

                      // ✉ Email Field
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: "Email address",
                          hintStyle: const TextStyle(color: Colors.white54),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.05),
                          enabledBorder: OutlineInputBorder(
                            borderSide: const BorderSide(color: Colors.white24),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Color(0xFF1877F3),
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          errorText: _emailError,
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Continue Button (ORIGINAL COLOR)
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isValid && !_loading
                              ? () =>
                                    widget.onNext(_emailController.text.trim())
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1877F3),
                            disabledBackgroundColor: Colors.white12,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  "Continue",
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 28),

                      Row(
                        children: const [
                          Expanded(child: Divider(color: Colors.white24)),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              "OR",
                              style: TextStyle(color: Colors.white54),
                            ),
                          ),
                          Expanded(child: Divider(color: Colors.white24)),
                        ],
                      ),

                      const SizedBox(height: 24),

                      _socialButton(
                        text: "Continue with Google",
                        icon: Icons.g_mobiledata_rounded,
                        onTap: _signUpWithGoogle,
                      ),

                      const SizedBox(height: 14),

                      _socialButton(
                        text: "Continue with Facebook",
                        icon: Icons.facebook_rounded,
                        onTap: _signUpWithFacebook,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
