import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../constants.dart';
import 'login_screen.dart';
import 'admin_register_student_screen.dart';

class AdminDashboard extends StatefulWidget {
  final String adminUsername;

  const AdminDashboard({super.key, required this.adminUsername});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final String backendUrl = AppConfig.backendUrl;
  final TextEditingController _searchController = TextEditingController();

  List<dynamic> allStudents = [];
  List<dynamic> allCourses = [];
  List<String> allTeachers = [];
  bool isLoading = true;
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    fetchDashboardData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> fetchDashboardData() async {
    try {
      final results = await Future.wait([
        http.get(Uri.parse('$backendUrl/admin/all-students-info/')),
        http.get(Uri.parse('$backendUrl/admin/courses')),
        http.get(Uri.parse('$backendUrl/admin/teachers')),
      ]);

      if (!mounted) return;

      List<dynamic> loadedStudents = allStudents;
      List<dynamic> loadedCourses = allCourses;
      List<String> loadedTeachers = allTeachers;

      if (results[0].statusCode == 200) {
        final data = jsonDecode(results[0].body);
        if (data['status'].toString().toLowerCase() == 'success') {
          loadedStudents = data['data'] ?? [];
        }
      }

      if (results[1].statusCode == 200) {
        final data = jsonDecode(results[1].body);
        if (data['status'].toString().toLowerCase() == 'success') {
          loadedCourses = data['courses'] ?? [];
        }
      }

      if (results[2].statusCode == 200) {
        final data = jsonDecode(results[2].body);
        if (data['status'].toString().toLowerCase() == 'success') {
          loadedTeachers = List<String>.from(
            (data['teachers'] ?? []).map((t) => t.toString()),
          );
        }
      }

      setState(() {
        allStudents = loadedStudents;
        allCourses = loadedCourses;
        allTeachers = loadedTeachers;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error loading data: $e"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _openRegistrationScreen({
    String? initialName,
    String? initialRollNumber,
    List<String> initialCourses = const [],
    bool isEditingExisting = false,
  }) async {
    final registered = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminRegisterStudentScreen(
          adminUsername: widget.adminUsername,
          initialName: initialName,
          initialRollNumber: initialRollNumber,
          initialCourses: initialCourses,
          isEditingExisting: isEditingExisting,
        ),
      ),
    );

    if (registered == true && mounted) {
      fetchDashboardData();
    }
  }

  Future<void> _showAddTeacherDialog() async {
    String username = '';
    String password = '';
    bool obscurePassword = true;
    String? usernameError;
    String? passwordError;

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          title: const Text(
            "Add New Faculty",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                autofocus: true,
                onChanged: (val) {
                  username = val;
                  if (usernameError != null) {
                    setDialogState(() => usernameError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: "Faculty Username",
                  hintText: "e.g. Sir Ahmed",
                  prefixIcon: const Icon(Icons.person),
                  errorText: usernameError,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                obscureText: obscurePassword,
                onChanged: (val) {
                  password = val;
                  if (passwordError != null) {
                    setDialogState(() => passwordError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: "Temporary Password",
                  hintText: "Min 3 characters",
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscurePassword ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () {
                      setDialogState(() => obscurePassword = !obscurePassword);
                    },
                  ),
                  errorText: passwordError,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
              ),
              onPressed: () async {
                final cleanUser = username.trim();
                bool hasError = false;

                if (cleanUser.isEmpty) {
                  usernameError = "Username is required.";
                  hasError = true;
                }
                if (password.length < 3) {
                  passwordError = "Minimum 3 characters.";
                  hasError = true;
                }
                if (hasError) {
                  setDialogState(() {});
                  return;
                }

                Navigator.pop(dialogContext);
                await _createTeacher(cleanUser, password);
              },
              child: const Text(
                "Create",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createTeacher(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$backendUrl/admin/add-teacher/'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "username": username,
          "password": password,
          "admin_username": widget.adminUsername,
        }),
      );

      if (!mounted) return;
      final data = jsonDecode(response.body);
      final ok =
          response.statusCode == 200 &&
          data['status'].toString().toLowerCase() == 'success';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            data['message'] ??
                data['detail'] ??
                (ok ? "Faculty account created!" : "Failed to create faculty."),
          ),
          backgroundColor: ok ? Colors.green : Colors.red,
        ),
      );

      if (ok) {
        await fetchDashboardData();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _showAddCourseDialog({String? preselectedTeacher}) async {
    if (allTeachers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "No teacher accounts found. Add a faculty account first.",
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    String courseName = '';
    String selectedTeacher =
        (preselectedTeacher != null && allTeachers.contains(preselectedTeacher))
        ? preselectedTeacher
        : allTeachers.first;
    String? dialogError;
    // baqi dialog code bilkul wahi rahega...
    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          title: const Text(
            "Create New Course",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                autofocus: true,
                onChanged: (val) {
                  courseName = val;
                  if (dialogError != null) {
                    setDialogState(() => dialogError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: "Course Name",
                  hintText: "e.g. Software Engineering",
                  prefixIcon: const Icon(Icons.class_),
                  errorText: dialogError,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                value: selectedTeacher,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: "Assign Teacher",
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(),
                ),
                items: allTeachers
                    .map(
                      (t) => DropdownMenuItem<String>(value: t, child: Text(t)),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setDialogState(() => selectedTeacher = val);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
              ),
              onPressed: () async {
                final cleanName = courseName.trim();
                if (cleanName.isEmpty) {
                  setDialogState(
                    () => dialogError = "Course name is required.",
                  );
                  return;
                }
                Navigator.pop(dialogContext);
                await _createCourse(cleanName, selectedTeacher);
              },
              child: const Text(
                "Create",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createCourse(String courseName, String teacherUsername) async {
    try {
      final response = await http.post(
        Uri.parse('$backendUrl/add-course/'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "course_name": courseName,
          "teacher_username": teacherUsername,
          "admin_username": widget.adminUsername,
        }),
      );

      if (!mounted) return;
      final data = jsonDecode(response.body);
      final ok =
          response.statusCode == 200 &&
          data['status'].toString().toLowerCase() == 'success';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            data['message'] ??
                data['detail'] ??
                (ok ? "Course created!" : "Failed to create course."),
          ),
          backgroundColor: ok ? Colors.green : Colors.red,
        ),
      );

      if (ok) {
        fetchDashboardData();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _showEnrollCourseDialog(dynamic student) async {
    final enrollments = (student['enrollments'] as List<dynamic>? ?? []);
    final alreadyEnrolled = enrollments
        .map((e) => (e['course_name'] ?? '').toString().trim())
        .toSet();

    final availableCourses = allCourses
        .map((c) => (c['course_name'] ?? '').toString().trim())
        .where((c) => c.isNotEmpty && !alreadyEnrolled.contains(c))
        .toList();

    if (availableCourses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("No more available courses to enroll."),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    String selectedCourse = availableCourses.first;

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          title: Text("Enroll ${student['name']}"),
          content: DropdownButtonFormField<String>(
            value: selectedCourse,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: "Select Course",
              border: OutlineInputBorder(),
            ),
            items: availableCourses
                .map((c) => DropdownMenuItem<String>(value: c, child: Text(c)))
                .toList(),
            onChanged: (val) {
              if (val != null) {
                setDialogState(() => selectedCourse = val);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
              ),
              onPressed: () async {
                Navigator.pop(dialogContext);
                await _enrollExistingStudent(
                  student['name'].toString(),
                  student['roll_number'].toString(),
                  selectedCourse,
                );
              },
              child: const Text(
                "Enroll",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _enrollExistingStudent(
    String name,
    String rollNumber,
    String courseName,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$backendUrl/admin/add-student/'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "name": name,
          "roll_number": rollNumber,
          "course_name": courseName,
          "admin_username": widget.adminUsername,
        }),
      );

      if (!mounted) return;
      final data = jsonDecode(response.body);
      final ok =
          response.statusCode == 200 &&
          data['status'].toString().toLowerCase() == 'success';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            data['message'] ?? data['detail'] ?? (ok ? "Enrolled!" : "Failed"),
          ),
          backgroundColor: ok ? Colors.green : Colors.red,
        ),
      );

      if (ok) {
        fetchDashboardData();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildStatCard(String title, String count, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(height: 4),
            Text(
              count,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              title,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingStudents = allStudents.where((s) {
      final status = (s['face_status'] ?? 'Pending').toString().toLowerCase();
      return status == 'pending';
    }).toList();

    final registeredCount = allStudents.length - pendingStudents.length;

    final filteredStudents = allStudents.where((s) {
      if (searchQuery.isEmpty) return true;
      final q = searchQuery.toLowerCase();
      final name = (s['name'] ?? '').toString().toLowerCase();
      final roll = (s['roll_number'] ?? '').toString().toLowerCase();
      return name.contains(q) || roll.contains(q);
    }).toList();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: Colors.grey[100],
        appBar: AppBar(
          title: const Text(
            'Admin Panel',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.blueAccent,
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: fetchDashboardData,
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () => Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              decoration: const BoxDecoration(
                color: Colors.blueAccent,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(22),
                  bottomRight: Radius.circular(22),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Admin: ${widget.adminUsername}",
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildStatCard(
                        "Total",
                        "${allStudents.length}",
                        Icons.people,
                      ),
                      const SizedBox(width: 8),
                      _buildStatCard(
                        "Registered",
                        "$registeredCount",
                        Icons.verified_user,
                      ),
                      const SizedBox(width: 8),
                      _buildStatCard(
                        "Pending",
                        "${pendingStudents.length}",
                        Icons.pending_actions,
                      ),
                      const SizedBox(width: 8),
                      _buildStatCard(
                        "Courses",
                        "${allCourses.length}",
                        Icons.class_,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              color: Colors.white,
              child: TabBar(
                labelColor: Colors.blueAccent,
                unselectedLabelColor: Colors.grey,
                indicatorColor: Colors.blueAccent,
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                tabs: [
                  Tab(
                    icon: const Icon(Icons.face_retouching_natural, size: 20),
                    text: "Pending (${pendingStudents.length})",
                  ),
                  Tab(
                    icon: const Icon(Icons.groups, size: 20),
                    text: "Students (${allStudents.length})",
                  ),
                  Tab(
                    icon: const Icon(Icons.class_, size: 20),
                    text: "Courses (${allCourses.length})",
                  ),
                ],
              ),
            ),
            Expanded(
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        // Tab 1: Pending Students
                        RefreshIndicator(
                          onRefresh: fetchDashboardData,
                          child: pendingStudents.isEmpty
                              ? ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  children: const [
                                    SizedBox(height: 100),
                                    Icon(
                                      Icons.check_circle_outline,
                                      size: 70,
                                      color: Colors.green,
                                    ),
                                    SizedBox(height: 12),
                                    Center(
                                      child: Text(
                                        "No pending face registrations!",
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    12,
                                    12,
                                    85,
                                  ),
                                  itemCount: pendingStudents.length,
                                  itemBuilder: (context, index) {
                                    final student = pendingStudents[index];
                                    final enrolledCourses =
                                        (student['enrollments']
                                                    as List<dynamic>? ??
                                                [])
                                            .map(
                                              (e) => (e['course_name'] ?? '')
                                                  .toString()
                                                  .trim(),
                                            )
                                            .where((c) => c.isNotEmpty)
                                            .toList();

                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor: Colors.orange
                                              .withValues(alpha: 0.15),
                                          child: const Icon(
                                            Icons.person_outline,
                                            color: Colors.orange,
                                          ),
                                        ),
                                        title: Text(
                                          student['name'] ?? '',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        subtitle: Text(
                                          "Roll: ${student['roll_number']}\nCourses: ${enrolledCourses.isEmpty ? 'None' : enrolledCourses.join(', ')}",
                                        ),
                                        isThreeLine: true,
                                        trailing: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.green,
                                          ),
                                          onPressed: () =>
                                              _openRegistrationScreen(
                                                initialName: student['name']
                                                    ?.toString(),
                                                initialRollNumber:
                                                    student['roll_number']
                                                        ?.toString(),
                                                initialCourses: enrolledCourses,
                                                isEditingExisting: true,
                                              ),
                                          child: const Text(
                                            "Scan 5 Faces",
                                            style: TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),

                        // Tab 2: All Students (Search + Enroll + Re-scan)
                        Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                              child: TextField(
                                controller: _searchController,
                                onChanged: (val) =>
                                    setState(() => searchQuery = val.trim()),
                                decoration: InputDecoration(
                                  hintText: "Search by name or roll number...",
                                  prefixIcon: const Icon(Icons.search),
                                  filled: true,
                                  fillColor: Colors.white,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 0,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: RefreshIndicator(
                                onRefresh: fetchDashboardData,
                                child: filteredStudents.isEmpty
                                    ? ListView(
                                        physics:
                                            const AlwaysScrollableScrollPhysics(),
                                        children: const [
                                          SizedBox(height: 80),
                                          Center(
                                            child: Text(
                                              "No students found.",
                                              style: TextStyle(
                                                color: Colors.grey,
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                    : ListView.builder(
                                        padding: const EdgeInsets.fromLTRB(
                                          12,
                                          12,
                                          12,
                                          85,
                                        ),
                                        itemCount: filteredStudents.length,
                                        itemBuilder: (context, index) {
                                          final student =
                                              filteredStudents[index];
                                          final enrollments =
                                              (student['enrollments']
                                                  as List<dynamic>? ??
                                              []);
                                          final courseNames = enrollments
                                              .map(
                                                (e) => (e['course_name'] ?? '')
                                                    .toString()
                                                    .trim(),
                                              )
                                              .where((c) => c.isNotEmpty)
                                              .toList();
                                          final faceStatus =
                                              (student['face_status'] ??
                                                      'Pending')
                                                  .toString();
                                          final isPending =
                                              faceStatus.toLowerCase() ==
                                              'pending';

                                          return Card(
                                            margin: const EdgeInsets.only(
                                              bottom: 8,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: ExpansionTile(
                                              leading: CircleAvatar(
                                                backgroundColor:
                                                    (isPending
                                                            ? Colors.orange
                                                            : Colors.green)
                                                        .withValues(
                                                          alpha: 0.15,
                                                        ),
                                                child: Icon(
                                                  isPending
                                                      ? Icons.warning_amber
                                                      : Icons.check_circle,
                                                  color: isPending
                                                      ? Colors.orange
                                                      : Colors.green,
                                                ),
                                              ),
                                              title: Text(
                                                student['name'] ?? '',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              subtitle: Text(
                                                "Roll: ${student['roll_number']}  •  $faceStatus",
                                              ),
                                              children: [
                                                const Divider(height: 1),
                                                if (enrollments.isEmpty)
                                                  const Padding(
                                                    padding: EdgeInsets.all(12),
                                                    child: Text(
                                                      "Not enrolled in any course yet.",
                                                      style: TextStyle(
                                                        color: Colors.redAccent,
                                                      ),
                                                    ),
                                                  )
                                                else
                                                  ...enrollments.map(
                                                    (c) => ListTile(
                                                      dense: true,
                                                      leading: const Icon(
                                                        Icons.menu_book,
                                                        color:
                                                            Colors.blueAccent,
                                                        size: 18,
                                                      ),
                                                      title: Text(
                                                        (c['course_name'] ?? '')
                                                            .toString(),
                                                      ),
                                                      subtitle: Text(
                                                        "Teacher: ${c['teacher'] ?? 'Unassigned'}",
                                                      ),
                                                    ),
                                                  ),
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.fromLTRB(
                                                        12,
                                                        4,
                                                        12,
                                                        12,
                                                      ),
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: OutlinedButton.icon(
                                                          onPressed: () =>
                                                              _showEnrollCourseDialog(
                                                                student,
                                                              ),
                                                          icon: const Icon(
                                                            Icons
                                                                .add_circle_outline,
                                                            size: 18,
                                                          ),
                                                          label: const Text(
                                                            "Add Course",
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                        child: ElevatedButton.icon(
                                                          style:
                                                              ElevatedButton.styleFrom(
                                                                backgroundColor:
                                                                    Colors
                                                                        .green,
                                                              ),
                                                          onPressed: () => _openRegistrationScreen(
                                                            initialName:
                                                                student['name']
                                                                    ?.toString(),
                                                            initialRollNumber:
                                                                student['roll_number']
                                                                    ?.toString(),
                                                            initialCourses:
                                                                courseNames,
                                                            isEditingExisting:
                                                                true,
                                                          ),
                                                          icon: const Icon(
                                                            Icons.camera_alt,
                                                            size: 18,
                                                            color: Colors.white,
                                                          ),
                                                          label: Text(
                                                            isPending
                                                                ? "Scan Faces"
                                                                : "Update Faces",
                                                            style:
                                                                const TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                              ),
                            ),
                          ],
                        ),

                        // Tab 3: Courses (Admin creates & assigns to Teachers)
                        // Tab 3: Faculty & Courses
                        Column(
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              color: Colors.blue[50],
                              child: Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _showAddTeacherDialog,
                                      icon: const Icon(
                                        Icons.person_add_alt_1,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        "Add Faculty",
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.blueAccent,
                                        side: const BorderSide(
                                          color: Colors.blueAccent,
                                        ),
                                        backgroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => _showAddCourseDialog(),
                                      icon: const Icon(
                                        Icons.add,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        "Add Course",
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.blueAccent,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: RefreshIndicator(
                                onRefresh: fetchDashboardData,
                                child: ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    12,
                                    12,
                                    85,
                                  ),
                                  children: [
                                    // Faculty Section
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        left: 4,
                                        bottom: 6,
                                      ),
                                      child: Text(
                                        "Faculty (${allTeachers.length})",
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ),
                                    if (allTeachers.isEmpty)
                                      const Card(
                                        child: Padding(
                                          padding: EdgeInsets.all(14),
                                          child: Text(
                                            "No faculty accounts yet. Tap 'Add Faculty' above.",
                                            style: TextStyle(
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ),
                                      )
                                    else
                                      ...allTeachers.map((teacherName) {
                                        final assignedCount = allCourses
                                            .where(
                                              (c) =>
                                                  (c['teacher_username'] ?? '')
                                                      .toString()
                                                      .trim()
                                                      .toLowerCase() ==
                                                  teacherName
                                                      .trim()
                                                      .toLowerCase(),
                                            )
                                            .length;

                                        return Card(
                                          margin: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: ListTile(
                                            leading: CircleAvatar(
                                              backgroundColor: Colors.teal
                                                  .withValues(alpha: 0.14),
                                              child: const Icon(
                                                Icons.person,
                                                color: Colors.teal,
                                              ),
                                            ),
                                            title: Text(
                                              teacherName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            subtitle: Text(
                                              assignedCount == 0
                                                  ? "No courses assigned yet"
                                                  : "$assignedCount course(s) assigned",
                                            ),
                                            trailing: IconButton(
                                              tooltip: "Assign Course",
                                              icon: const Icon(
                                                Icons.add_circle_outline,
                                                color: Colors.blueAccent,
                                              ),
                                              onPressed: () =>
                                                  _showAddCourseDialog(
                                                    preselectedTeacher:
                                                        teacherName,
                                                  ),
                                            ),
                                          ),
                                        );
                                      }),

                                    const SizedBox(height: 14),

                                    // Courses Section
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        left: 4,
                                        bottom: 6,
                                      ),
                                      child: Text(
                                        "Courses (${allCourses.length})",
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ),
                                    if (allCourses.isEmpty)
                                      const Card(
                                        child: Padding(
                                          padding: EdgeInsets.all(14),
                                          child: Text(
                                            "No courses created yet.",
                                            style: TextStyle(
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ),
                                      )
                                    else
                                      ...allCourses.map((course) {
                                        final courseName =
                                            (course['course_name'] ?? '')
                                                .toString();
                                        final teacherName =
                                            (course['teacher_username'] ??
                                                    'Unassigned')
                                                .toString();

                                        return Card(
                                          margin: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: ListTile(
                                            leading: CircleAvatar(
                                              backgroundColor: Colors.blueAccent
                                                  .withValues(alpha: 0.12),
                                              child: const Icon(
                                                Icons.menu_book,
                                                color: Colors.blueAccent,
                                              ),
                                            ),
                                            title: Text(
                                              courseName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            subtitle: Text(
                                              "Assigned Teacher: $teacherName",
                                            ),
                                          ),
                                        );
                                      }),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openRegistrationScreen(),
          backgroundColor: Colors.blueAccent,
          icon: const Icon(Icons.person_add, color: Colors.white),
          label: const Text(
            "Register Student",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}
