import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/screens/authantication/command/registration_flow.dart';
import 'package:flutter_application_1/screens/authantication/command/not_you.dart';
import 'package:flutter_application_1/screens/authantication/command/splash.dart';
import 'package:flutter_application_1/screens/authantication/functions/delete_user.dart';
import 'package:flutter_application_1/screens/commands/alertBox/reset_password_onfirm.dart';
import 'package:flutter_application_1/screens/commands/functions/get_firestore_profile.dart';
import '../../commands/alertBox/show_custom_alert.dart';
import '../command/email_verify_checker.dart';
import '../functions/loading_overlay.dart';
import '../models/user.dart';
import 'session_manager.dart';

class SaveUser {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  SaveUser() {
    _firestore.settings = const Settings(persistenceEnabled: false);
  }

  // =========================================================================================
  // SAFE FIRESTORE WRITE
  // =========================================================================================
  Future<void> safeWrite(String uid, Map<String, dynamic> data) async {
    int retries = 0;

    while (retries < 3) {
      try {
        await _firestore
            .collection('users')
            .doc(uid)
            .set(data)
            .timeout(const Duration(seconds: 10));
        return;
      } on TimeoutException {
        retries++;
        if (retries == 3) throw Exception("Connection timeout.");
      } on FirebaseException catch (e) {
        retries++;
        if (retries == 3) throw Exception(e.message ?? "Firestore error.");
      } catch (_) {
        retries++;
        if (retries == 3) throw Exception("Network error.");
      }
      await Future.delayed(const Duration(seconds: 2));
    }
  }

  // =========================================================================================
  // COMMON: FIRESTORE SAVE LOGIC
  // =========================================================================================
  Future<void> createAccountFirestore({
    required User firebaseUser,
    required Map<String, dynamic> data,
  }) async {
    await safeWrite(firebaseUser.uid, data);
    // await firebaseUser.sendEmailVerification();
  }

  // =========================================================================================
  // SUCCESS FLOW — MOVE TO EMAIL VERIFY PAGE
  // =========================================================================================
Future<void> handleVerifiedFlow(
  BuildContext context,
  User existUser,
  String email,
  List<String> roles,
) async {
  if (!context.mounted) return;

  final displayName = existUser.displayName ?? "";
  final photoUrl = existUser.photoURL ?? "";

  Navigator.pushReplacement(
    context,
    MaterialPageRoute(
      builder: (_) => NotYouScreen(
        email: email,
        name: displayName,
        photoUrl: photoUrl,
        roles: roles,
        buttonText: "Change Password",
        page: 'signup',

        // =============== NOT YOU ===============
        onNotYou: () async {
          final nav = navigatorKey.currentState;
          if (nav == null) return;

          final dialogCtx = nav.overlay!.context;
          await showResetPasswordConfirmDialog(dialogCtx, email: email);
          // stays on NotYouScreen when closed
        },

        // =============== CONTINUE ===============
        onContinue: () async {
          final nav = navigatorKey.currentState;
          if (nav == null) return;

          nav.pushReplacement(
            MaterialPageRoute(builder: (_) => SplashScreen()),
          );

          await FirebaseAuth.instance.signOut();
        },
      ),
    ),
  );
}




  // =========================================================================================
  // USER NOT VERIFIED → NOT YOU SCREEN
  // =========================================================================================
  Future<void> handleNotVerifiedFlow(
    BuildContext context,
    User existUser,
    String email,
    List<String> roles,
  ) async {
    if (!context.mounted) return;

    final uid = existUser.uid;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => NotYouScreen(
          email: email,
          name: existUser.displayName ?? "",
          photoUrl: existUser.photoURL ?? "",
          roles: roles,
          buttonText: "Not You?",
          page: 'signup',

          // ================== NOT YOU ==================
          onNotYou: () async {
            final nav = navigatorKey.currentState;
            if (nav == null) return;

            final dialogCtx = nav.overlay!.context;

            await showCustomAlert(
              dialogCtx,
              title: "Delete Account?",
              message: "Are you sure you want to delete this profile?",
              isError: true,
              buttonText: "Delete",
              onOk: () async {
                final success = await AuthHelper.deleteUserUsingUid(uid);

                if (!success) {
                  messengerKey.currentState?.showSnackBar(
                    const SnackBar(content: Text("Delete failed. Try again.")),
                  );
                  return;
                }

                await FirebaseAuth.instance.signOut();
                nav.pushReplacement(
                  MaterialPageRoute(builder: (_) => const RegistrationFlow()),
                );
              },

              // 🚫 Removed auto sign-out on close
              onClose: () async {
                // Do nothing. Let the user continue.
              },
            );
          },

          // ================== CONTINUE ==================
          onContinue: () async {
            final nav = navigatorKey.currentState;
            if (nav == null) return;

            // Go to email verification checker screen
            nav.pushReplacement(
              MaterialPageRoute(
                builder: (_) => EmailVerifyChecker(roles: roles),
              ),
            );
          },
        ),
      ),
    );
  }

  // =========================================================================================
  // WRONG PASSWORD → CANNOT PROCEED
  // =========================================================================================
  Future<void> handleWrongPasswordFlow(BuildContext context) async {
    await showCustomAlert(
      context,
      title: "Email Already Registered",
      message: "The password is wrong. Use 'Forgot Password' to reset it.",
      isError: true,
    );
    await FirebaseAuth.instance.signOut();
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => SplashScreen()),
    );
  }

  // =========================================================================================
  // EMAIL ALREADY EXISTS HANDLER — SHARED BY BOTH CUSTOMER & COMPANY
  // =========================================================================================
  Future<void> handleEmailAlreadyInUse(
    BuildContext context,
    String email,
    String password,
  ) async {
    try {
      final existCred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final existUser = existCred.user!;
      await existUser.reload();

      if (!context.mounted) return;

      // 🔥 FETCH ROLES FROM FIRESTORE
      final List<String> roles = await fetchUserRoles(existUser.uid);

      if (existUser.emailVerified) {
        if (!context.mounted) return;
        await handleVerifiedFlow(context, existUser, email, roles);
      } else {
        if (!context.mounted) return;
        await handleNotVerifiedFlow(context, existUser, email, roles);
      }
    } on FirebaseAuthException {
      if (!context.mounted) return;
      await handleWrongPasswordFlow(context);
    }
  }

  // =========================================================================================
  // COMMON REGISTRATION LOGIC (USED BY BOTH CUSTOMER & COMPANY)
  // =========================================================================================
  Future<User> registerAccount({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = credential.user!;
    await user.updateDisplayName(displayName);
    await user.reload();

    return user;
  }

  // =========================================================================================
  // SAVE CUSTOMER
  // =========================================================================================
  Future<void> saveUser(CustomerAuth user, BuildContext context) async {
    if (!context.mounted) return;
    LoadingOverlay.show(context, message: "Creating your account...");

    try {
      // CREATE FIREBASE USER
      final firebaseUser = await registerAccount(
        email: user.email,
        password: user.password,
        displayName: user.firstName,
      );

      // SAVE TO FIRESTORE
      await createAccountFirestore(
        firebaseUser: firebaseUser,
        data: {
          'uid': firebaseUser.uid,
          'role': user.roles,
          'firstName': user.firstName,
          'lastName': user.lastName,        
          'email': user.email,
          'verified': false,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );

      LoadingOverlay.hide();

      await SessionManager.saveProfile(
        user.email,
        user.firstName,
        user.password,
        user.roles,
        null,
      );

      if (!context.mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => EmailVerifyChecker(roles: user.roles),
        ),
      );
    }
    // EMAIL ALREADY EXISTS
    on FirebaseAuthException catch (e) {
      // LoadingOverlay.hide();
      // await SessionManager.clearAll();

      if (e.code == "email-already-in-use") {
        if (!context.mounted) return;
        return await handleEmailAlreadyInUse(
          context,
          user.email,
          user.password,
        );
      }
      if (!context.mounted) return;
      await showCustomAlert(
        context,
        title: "Authentication Error",
        message: e.code == 'weak-password'
            ? "Password is too weak."
            : (e.message ?? "Authentication failed."),
        isError: true,
      );

      if (_auth.currentUser != null) await _auth.currentUser!.delete();
    }
    // GENERAL ERROR
    catch (e) {
      // LoadingOverlay.hide();
      // await SessionManager.clearAll();

      String msg = e.toString().contains("network")
          ? "Internet connection lost. Please try again."
          : e.toString();
      if (!context.mounted) return;
      await showCustomAlert(
        context,
        title: "Error",
        message: msg,
        isError: true,
      );

      if (_auth.currentUser != null) await _auth.currentUser!.delete();
    }
  }

  // =========================================================================================
  // SAVE COMPANY  (USES SAME SHARED LOGIC)
  // =========================================================================================
  Future<void> saveCompany(CompanyAuth user, BuildContext context) async {
    if (!context.mounted) return;
    LoadingOverlay.show(context, message: "Registering your business...");

    try {
      final firebaseUser = await registerAccount(
        email: user.email,
        password: user.password,
        displayName: user.companyName,
      );

      await createAccountFirestore(
        firebaseUser: firebaseUser,
        data: {
          'uid': firebaseUser.uid,
          'role': user.roles,
          'companyName': user.companyName,         
          'email': user.email,          
          'verified': false,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );

      LoadingOverlay.hide();

      await SessionManager.saveProfile(
        user.email,
        user.companyName,
        user.password,
        user.roles,
        null,
      );

      if (!context.mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => EmailVerifyChecker(roles: user.roles),
        ),
      );
    } on FirebaseAuthException catch (e) {
      // LoadingOverlay.hide();
      // await SessionManager.clearAll();

      if (e.code == "email-already-in-use") {
        if (!context.mounted) return;
        return await handleEmailAlreadyInUse(
          context,
          user.email,
          user.password,
        );
      }

      if (!context.mounted) return;
      await showCustomAlert(
        context,
        title: "Authentication Error",
        message: e.code == 'weak-password'
            ? "Password is too weak."
            : (e.message ?? "Authentication failed."),
        isError: true,
      );

      if (_auth.currentUser != null) await _auth.currentUser!.delete();
    } catch (e) {
      // LoadingOverlay.hide();
      // await SessionManager.clearAll();

      String msg = e.toString().contains("network")
          ? "Internet connection lost. Please try again."
          : e.toString();
      if (!context.mounted) return;
      await showCustomAlert(
        context,
        title: "Error",
        message: msg,
        isError: true,
      );

      if (_auth.currentUser != null) await _auth.currentUser!.delete();
    }
  }
}

Future<void> saveSocialUser({
  required BuildContext context,
  required User firebaseUser,
  required List<String> roles,
  required String provider,
}) async {
  if (!context.mounted) return;

  LoadingOverlay.show(context, message: "Creating your account...");

  try {
    // 🔹 COMMON DATA
    final baseData = {
      'uid': firebaseUser.uid,
      'email': firebaseUser.email,
      'role': roles,
      'verified': firebaseUser.emailVerified,
      'createdAt': FieldValue.serverTimestamp(),
    };

    // 🔹 ROLE BASED DATA
    Map<String, dynamic> roleData = {};

    if (roles.contains("customer")) {
      roleData = {
        'firstName': firebaseUser.displayName ?? "",
        'lastName': "",
      };
    }

    if (roles.contains("company")) {
      roleData = {
        'companyName': firebaseUser.displayName ?? "",
      };
    }

    // 🔹 SAVE TO FIRESTORE
    // await createAccountFirestore(
    //   firebaseUser: firebaseUser,
    //   data: {
    //     ...baseData,
    //     ...roleData,
    //   },
    // );

    LoadingOverlay.hide();

    // 🔹 SAVE SESSION
    await SessionManager.saveProfile(
      firebaseUser.email ?? "",
      firebaseUser.displayName ?? "",
      '', // no password for social login
      roles,
      null,
    );

    if (!context.mounted) return;

    // 🔹 NAVIGATION (reuse existing flow)
    if (firebaseUser.emailVerified) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => SplashScreen(),
        ),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => EmailVerifyChecker(roles: roles),
        ),
      );
    }
  } catch (e) {
    LoadingOverlay.hide();

    if (!context.mounted) return;

    await showCustomAlert(
      context,
      title: "Error",
      message: "Social sign-up failed. Please try again.",
      isError: true,
    );

    // if (_auth.currentUser != null) {
    //   await _auth.currentUser!.delete();
    // }
  }
}

