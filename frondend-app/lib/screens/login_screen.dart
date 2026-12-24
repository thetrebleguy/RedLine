import 'package:flutter/material.dart';
import 'package:hirewire/services/auth_service.dart';
import 'package:hirewire/utils/app_colors.dart';
import 'dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _companyController = TextEditingController();
  final _authService = AuthService();

  bool _isLogin = true;
  String _selectedRole = "student";
  final List<String> _specialties = [
    "UI/UX",
    "DevOps",
    "Game Dev",
    "Web Dev",
    "Frontend",
    "Backend",
    "FullStack",
  ];
  String _selectedSpecialty = "UI/UX";
  bool _isWorking = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _companyController.dispose();
    super.dispose();
  }

  Future<void> _handleAuth() async {
    final email = _emailController.text;
    final password = _passwordController.text;

    final bool success;
    if (_isLogin) {
      success = await _authService.login(email, password);
    } else {
      success = await _authService.register(
        email: email,
        password: password,
        userName: _nameController.text,
        phoneNumber: _phoneController.text,
        role: _selectedRole.toLowerCase(),
        currentCompany: _isWorking ? _companyController.text : "None",
        specialization: _selectedSpecialty,
      );
    }

    if (!mounted) return;

    if (success) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const DashboardScreen()),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Authentication Failed!")));
    }
  }

  Widget _buildCustomTextField({
    required TextEditingController controller,
    required String labelText,
    bool obscureText = false,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: const TextStyle(color: AppColors.textMuted),
          filled: true,
          fillColor: AppColors.surfaceCard,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.white10),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.mainRed, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleFields(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 12),
        Theme(
          data: Theme.of(context).copyWith(canvasColor: AppColors.surfaceCard),
          child: DropdownButtonFormField<String>(
            initialValue: _selectedRole,
            decoration: InputDecoration(
              labelText: "Select Role",
              labelStyle: const TextStyle(color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.surfaceCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: const [
              DropdownMenuItem(
                value: "student",
                child: Text("Student", style: TextStyle(color: Colors.white)),
              ),
              DropdownMenuItem(
                value: "expert",
                child: Text(
                  "Expert / Mentor",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
            onChanged: (val) =>
                setState(() => _selectedRole = val ?? "student"),
          ),
        ),
        if (_selectedRole == "expert") ...[
          const SizedBox(height: 12),
          Theme(
            data: Theme.of(
              context,
            ).copyWith(canvasColor: AppColors.surfaceCard),
            child: DropdownButtonFormField<String>(
              initialValue: _selectedSpecialty,
              decoration: InputDecoration(
                labelText: "Specialty Field",
                labelStyle: const TextStyle(color: AppColors.textMuted),
                filled: true,
                fillColor: AppColors.surfaceCard,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: _specialties
                  .map(
                    (s) => DropdownMenuItem(
                      value: s,
                      child: Text(
                        s,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (val) =>
                  setState(() => _selectedSpecialty = val ?? "Web Dev"),
            ),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            title: const Text(
              "Working at a company?",
              style: TextStyle(color: Colors.white, fontSize: 14),
            ),
            activeColor: AppColors.mainRed,
            value: _isWorking,
            onChanged: (val) => setState(() => _isWorking = val ?? false),
          ),
          if (_isWorking)
            _buildCustomTextField(
              controller: _companyController,
              labelText: "Company Name",
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgBlue,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                "REDLINE",
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: AppColors.mainRed,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                "From Red, on Line, to Point",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 40),
              Text(
                _isLogin ? "Welcome Back" : "Create Account",
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              if (!_isLogin) ...[
                _buildCustomTextField(
                  controller: _nameController,
                  labelText: "Full Name",
                ),
                _buildCustomTextField(
                  controller: _phoneController,
                  labelText: "Phone Number",
                ),
              ],
              _buildCustomTextField(
                controller: _emailController,
                labelText: "Email Address",
              ),
              _buildCustomTextField(
                controller: _passwordController,
                labelText: "Password",
                obscureText: true,
              ),
              if (!_isLogin) _buildRoleFields(context),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _handleAuth,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.mainRed,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    _isLogin ? "Login" : "Register",
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => setState(() => _isLogin = !_isLogin),
                child: Text(
                  _isLogin
                      ? "Don't have an account? Register"
                      : "Already have an account? Login",
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
