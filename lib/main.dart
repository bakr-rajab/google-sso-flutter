import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const GoogleSSOTestApp());
}

class GoogleSSOTestApp extends StatelessWidget {
  const GoogleSSOTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Google SSO Test',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const SSOTestPage(),
    );
  }
}

class SSOTestPage extends StatefulWidget {
  const SSOTestPage({super.key});

  @override
  State<SSOTestPage> createState() => _SSOTestPageState();
}

class _SSOTestPageState extends State<SSOTestPage> {
  // Use the new GoogleSignIn.instance singleton
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  String _status = 'Not signed in';
  String _idToken = '';
  String _backendResponse = '';
  GoogleSignInAccount? _currentUser;
  bool _isLoading = false;
  bool _isInitialized = false;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _authSubscription;

  // Your backend API URL
  final String _backendUrl = 'https://api.khatem.sa/auth/sso/google';
  
  // Your iOS Client ID from Google Cloud Console
  static const String _iosClientId = '430828910325-rq4l9egnsq9m0qiaf437ccq7vme970d7.apps.googleusercontent.com';

  @override
  void initState() {
    super.initState();
    _initializeGoogleSignIn();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeGoogleSignIn() async {
    setState(() {
      _status = 'Initializing Google Sign-In...';
      _isLoading = true;
    });

    try {
      // Initialize Google Sign-In with the iOS client ID
      await _googleSignIn.initialize(
        clientId: _iosClientId,
        // serverClientId is used if you need server-side auth
        // serverClientId: 'YOUR_SERVER_CLIENT_ID',
      );

      // Listen to authentication events
      _authSubscription = _googleSignIn.authenticationEvents.listen(
        _handleAuthenticationEvent,
        onError: _handleAuthenticationError,
      );

      setState(() {
        _isInitialized = true;
        _status = 'Initialized. Ready to sign in.';
        _isLoading = false;
      });

      // Try lightweight authentication (silent sign-in)
      _googleSignIn.attemptLightweightAuthentication();
    } catch (e) {
      setState(() {
        _status = 'Initialization failed: $e';
        _isLoading = false;
      });
    }
  }

  void _handleAuthenticationEvent(GoogleSignInAuthenticationEvent event) {
    switch (event) {
      case GoogleSignInAuthenticationEventSignIn(:final user):
        setState(() {
          _currentUser = user;
          _status = 'Signed in as: ${user.email}';
        });
        // Get the ID token from authentication
        _processSignedInUser(user);
        break;
      case GoogleSignInAuthenticationEventSignOut():
        setState(() {
          _currentUser = null;
          _status = 'Signed out';
          _idToken = '';
          _backendResponse = '';
        });
        break;
    }
  }

  void _handleAuthenticationError(Object error) {
    setState(() {
      _status = 'Authentication error: $error';
      _isLoading = false;
    });
  }

  Future<void> _processSignedInUser(GoogleSignInAccount user) async {
    setState(() {
      _isLoading = true;
      _status = 'Getting ID token...';
    });

    try {
      // The ID token is available from the authentication object directly
      final auth = user.authentication;
      final idToken = auth.idToken;
      
      if (idToken != null) {
        setState(() {
          _idToken = idToken;
          _status = 'Got ID token, sending to backend...';
        });
        await _sendTokenToBackend(idToken);
      } else {
        setState(() {
          _status = 'No ID token received';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error getting token: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _handleSignIn() async {
    if (!_isInitialized) {
      await _initializeGoogleSignIn();
      return;
    }

    setState(() {
      _isLoading = true;
      _status = 'Signing in...';
      _backendResponse = '';
    });

    try {
      if (_googleSignIn.supportsAuthenticate()) {
        await _googleSignIn.authenticate();
      } else {
        setState(() {
          _status = 'Platform does not support authenticate()';
          _isLoading = false;
        });
      }
    } catch (error) {
      setState(() {
        _status = 'Sign in error: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _sendTokenToBackend(String idToken) async {
    try {
      final response = await http.post(
        Uri.parse(_backendUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept-Language': 'ar', // Test Arabic translation
        },
        body: jsonEncode({'token': idToken}),
      );

      final responseBody = jsonDecode(response.body);
      
      setState(() {
        _backendResponse = const JsonEncoder.withIndent('  ').convert(responseBody);
        if (response.statusCode == 200 || response.statusCode == 201) {
          _status = '✅ Success! Logged in via backend';
        } else {
          _status = '❌ Backend error: ${response.statusCode}';
        }
        _isLoading = false;
      });
    } catch (error) {
      setState(() {
        _status = 'Backend request error: $error';
        _backendResponse = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _handleSignOut() async {
    await _googleSignIn.signOut();
    setState(() {
      _status = 'Signed out';
      _idToken = '';
      _backendResponse = '';
      _currentUser = null;
    });
  }

  void _copyToken() {
    debugPrint('ID Token: $_idToken');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Token printed to console')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Google SSO Test'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          if (_currentUser != null)
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: _handleSignOut,
              tooltip: 'Sign Out',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (_isLoading)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        if (_isLoading) const SizedBox(width: 8),
                        Expanded(child: Text(_status)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Sign In Button
            if (_currentUser == null)
              ElevatedButton.icon(
                onPressed: _isLoading ? null : _handleSignIn,
                icon: const Icon(Icons.login),
                label: const Text('Sign in with Google'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
              ),

            // User Info Card
            if (_currentUser != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'User Info (from Google)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (_currentUser!.photoUrl != null)
                        Center(
                          child: CircleAvatar(
                            radius: 40,
                            backgroundImage: NetworkImage(_currentUser!.photoUrl!),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text('Email: ${_currentUser!.email}'),
                      Text('Name: ${_currentUser!.displayName ?? 'N/A'}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // ID Token Card
            if (_idToken.isNotEmpty) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'ID Token',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy),
                            onPressed: _copyToken,
                            tooltip: 'Copy to console',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _idToken.length > 100
                              ? '${_idToken.substring(0, 100)}...'
                              : _idToken,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Backend Response Card
            if (_backendResponse.isNotEmpty) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Backend Response',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _backendResponse.contains('error')
                              ? Colors.red[50]
                              : Colors.green[50],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _backendResponse,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Test Buttons
            if (_currentUser != null)
              OutlinedButton.icon(
                onPressed: _isLoading
                    ? null
                    : () {
                        if (_idToken.isNotEmpty) {
                          _sendTokenToBackend(_idToken);
                        } else {
                          _processSignedInUser(_currentUser!);
                        }
                      },
                icon: const Icon(Icons.refresh),
                label: const Text('Retry Backend Call'),
              ),

            const SizedBox(height: 32),

            // Info Section
            Card(
              color: Colors.blue[50],
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Setup Instructions',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '1. Add your iOS Client ID to ios/Runner/Info.plist\n'
                      '2. Add your reversed client ID as URL scheme\n'
                      '3. Make sure the same client ID is in your backend .env\n'
                      '4. Backend should accept this client ID in GOOGLE_CLIENT_ID_IOS',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}