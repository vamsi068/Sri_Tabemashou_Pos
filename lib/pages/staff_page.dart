import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../services/pos_location_service.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class _RoleDef {
  const _RoleDef({
    required this.name,
    required this.permissions,
    required this.icon,
    required this.accent,
  });

  final String name;
  final String permissions;
  final IconData icon;
  final Color accent;
}

class PosStaffPage extends StatefulWidget {
  const PosStaffPage({
    super.key,
    required this.controller,
    this.searchQuery = '',
    this.onOpenSecuritySettings,
  });

  final PosController controller;
  final String searchQuery;
  final VoidCallback? onOpenSecuritySettings;

  @override
  State<PosStaffPage> createState() => _PosStaffPageState();
}

class _PosStaffPageState extends State<PosStaffPage> {
  String _activeTab = 'All Staff';
  String _roleFilter = 'All';
  int _page = 0;
  static const int _pageSize = 7;

  static const _tabs = [
    'All Staff',
    'Attendance',
    'Shifts & Schedule',
    'Roles & Permissions',
    'Payroll',
    'Leave Requests',
    'Performance',
  ];

  final List<_RoleDef> _roles = [
    const _RoleDef(
      name: 'Cashier',
      permissions: 'POS, Orders, Payments',
      icon: Icons.point_of_sale_outlined,
      accent: PosColors.emerald,
    ),
    const _RoleDef(
      name: 'Supervisor',
      permissions: 'All modules, Refunds, Reports',
      icon: Icons.verified_user_outlined,
      accent: Color(0xFFD69A2D),
    ),
    const _RoleDef(
      name: 'Kitchen',
      permissions: 'Kitchen Display only',
      icon: Icons.restaurant_outlined,
      accent: Color(0xFFE05A47),
    ),
    const _RoleDef(
      name: 'Waiter',
      permissions: 'Tables, Orders, Menu',
      icon: Icons.person_outline_rounded,
      accent: Color(0xFF2B7AC2),
    ),
  ];

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? PosColors.dangerText : PosColors.emerald,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static String _normalizeRole(PosStaffMember m) {
    if (m.isAdmin) return 'Admin';
    final l = m.jobTitle.toLowerCase();
    if (l.contains('cashier')) return 'Cashier';
    if (l.contains('super') || l.contains('manager')) return 'Supervisor';
    if (l.contains('kitchen') || l.contains('kds') || l.contains('chef')) {
      return 'Kitchen';
    }
    if (l.contains('waiter') || l.contains('server')) return 'Waiter';
    return m.jobTitle.trim().isEmpty ? 'Staff' : m.jobTitle.trim();
  }

  static ({String shift, String timing}) _shiftForMember(
      PosStaffMember m, int index) {
    if (m.isAdmin) {
      return (shift: 'Shift A', timing: '10:00 AM – 6:00 PM');
    }
    final r = _normalizeRole(m);
    if (r == 'Kitchen') {
      return (shift: 'Shift A', timing: '11:00 AM – 11:00 PM');
    }
    if (index.isOdd) {
      return (shift: 'Shift B', timing: '4:00 PM – 11:00 PM');
    }
    return (shift: 'Shift A', timing: '10:00 AM – 6:00 PM');
  }

  static String _joinedLabel(DateTime? dt) {
    if (dt == null) return 'Active Member';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return 'Joined ${months[dt.month - 1]} ${dt.year}';
  }

  static String _todayDateLabel() {
    final now = DateTime.now();
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]} ${now.year}';
  }

  static String _todayIsoDate() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static String _currentMonthKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  static String _currentMonthLabel() {
    final now = DateTime.now();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[now.month - 1]} ${now.year}';
  }

  static String _fmtTime(DateTime dt) {
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m ${dt.hour >= 12 ? 'PM' : 'AM'}';
  }

  static ({Color bg, Color fg}) _roleColors(String role) {
    switch (role.toLowerCase()) {
      case 'cashier':
        return (bg: PosColors.successBg, fg: PosColors.successText);
      case 'supervisor':
        return (bg: PosColors.warningBg, fg: PosColors.warningText);
      case 'kitchen':
        return (bg: PosColors.dangerBg, fg: PosColors.dangerText);
      case 'waiter':
        return (bg: PosColors.infoBg, fg: PosColors.infoText);
      case 'admin':
        return (bg: PosColors.tealSoft, fg: PosColors.sidebarDeep);
      default:
        return (bg: PosColors.neutralBg, fg: PosColors.neutralText);
    }
  }

  // Resolve today's live attendance record for a staff member (DB record or live login log)
  ({String checkIn, String status}) _attendanceFor(
      PosController c, PosStaffMember m, int idx) {
    final today = _todayIsoDate();
    final saved = c.staffAttendance
        .where((a) => a.staffUserId == m.userId && a.attendanceDate == today)
        .firstOrNull;
    if (saved != null) {
      return (checkIn: saved.checkInLabel, status: saved.status);
    }
    if (m.lastLoginAt != null) {
      final now = DateTime.now();
      final l = m.lastLoginAt!;
      if (l.year == now.year && l.month == now.month && l.day == now.day) {
        return (checkIn: _fmtTime(l), status: 'On time');
      }
    }
    if (!m.isActive) {
      return (checkIn: '—', status: 'Absent');
    }
    return (checkIn: _shiftForMember(m, idx).shift == 'Shift B' ? '4:00 PM' : '10:00 AM',
        status: m.isAdmin ? 'On time' : 'Upcoming');
  }

  // Resolve current month's payroll record for a staff member
  PosStaffPayrollRecord? _payrollFor(PosController c, PosStaffMember m) {
    final mk = _currentMonthKey();
    return c.staffPayroll
        .where((p) => p.staffUserId == m.userId && p.monthKey == mk)
        .firstOrNull;
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Dialogs (Staff CRUD, Attendance, Payroll, Leave, Roles, Full Schedule)
  // ──────────────────────────────────────────────────────────────────────────
  Future<void> _showAddStaffDialog({String? preselectedRole}) async {
    final fullNameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final pwCtrl = TextEditingController();
    final roleNames = _roles.map((r) => r.name).toList();
    String selectedJob =
        preselectedRole != null && roleNames.contains(preselectedRole)
            ? preselectedRole
            : roleNames.first;
    bool obscure = false;
    bool submitting = false;
    String? err;

    String generateTempPassword() {
      const chars =
          'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789@#';
      final rng = math.Random.secure();
      return List.generate(10, (_) => chars[rng.nextInt(chars.length)]).join();
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Add New Staff',
              style: PosText.display(19, color: PosColors.ink)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Create a login email & password for your staff member. Staff login is protected by Restaurant Wi-Fi & GPS verification.',
                    style: PosText.body(12, color: PosColors.muted),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: fullNameCtrl,
                    decoration: _deco('Staff Full Name'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _deco('Staff Login Email'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedJob,
                    decoration: _deco('Role'),
                    items: roleNames
                        .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedJob = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: pwCtrl,
                          obscureText: obscure,
                          decoration:
                              _deco('Staff Password (min 6 chars)').copyWith(
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setDialogState(() => obscure = !obscure),
                              icon: Icon(
                                obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => setDialogState(
                          () => pwCtrl.text = generateTempPassword(),
                        ),
                        child: const Text('Generate'),
                      ),
                    ],
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(err!,
                        style: PosText.body(12, color: PosColors.dangerText)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PosColors.sidebar),
              onPressed: submitting
                  ? null
                  : () async {
                      final email = emailCtrl.text.trim();
                      final pw = pwCtrl.text;
                      final name = fullNameCtrl.text.trim();
                      if (email.isEmpty || !email.contains('@')) {
                        setDialogState(
                            () => err = 'Enter a valid staff email.');
                        return;
                      }
                      if (pw.length < 6) {
                        setDialogState(() =>
                            err = 'Password must be at least 6 characters.');
                        return;
                      }
                      setDialogState(() {
                        submitting = true;
                        err = null;
                      });
                      try {
                        await widget.controller.createStaffMember(
                          email: email,
                          password: pw,
                          fullName:
                              name.isEmpty ? email.split('@').first : name,
                          jobTitle: selectedJob,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        _snack('Staff account created ($email)!');
                      } catch (e) {
                        setDialogState(() {
                          submitting = false;
                          err = e.toString();
                        });
                      }
                    },
              child: const Text('Create Staff Login'),
            ),
          ],
        ),
      ),
    );
    fullNameCtrl.dispose();
    emailCtrl.dispose();
    pwCtrl.dispose();
  }

  Future<void> _showEditStaffDialog(PosStaffMember staff) async {
    final nameCtrl = TextEditingController(text: staff.fullName);
    final roleNames = _roles.map((r) => r.name).toList();
    final curNorm = _normalizeRole(staff);
    if (!roleNames.contains(curNorm) && !staff.isAdmin) {
      roleNames.add(curNorm);
    }
    String role = staff.isAdmin
        ? 'Owner / Admin'
        : (roleNames.contains(curNorm) ? curNorm : roleNames.first);
    bool active = staff.isActive;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Edit Staff — ${staff.fullName}',
              style: PosText.display(18, color: PosColors.ink)),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: _deco('Full Name'),
                ),
                const SizedBox(height: 10),
                if (!staff.isAdmin) ...[
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: _deco('Role'),
                    items: roleNames
                        .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlg(() => role = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('POS Access Enabled',
                        style: PosText.body(13,
                            color: PosColors.ink, weight: FontWeight.w600)),
                    value: active,
                    activeTrackColor: PosColors.emerald,
                    onChanged: (v) => setDlg(() => active = v),
                  ),
                ] else
                  Text(
                      'Primary Admin account (${staff.email}) — unrestricted access.',
                      style: PosText.body(12, color: PosColors.muted)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            if (!staff.isAdmin)
              TextButton(
                onPressed: saving
                    ? null
                    : () {
                        Navigator.of(ctx).pop();
                        _showResetPasswordDialog(staff);
                      },
                child: const Text('Reset Password'),
              ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PosColors.sidebar),
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() => saving = true);
                      try {
                        await widget.controller.updateStaffMember(
                          userId: staff.userId,
                          fullName: nameCtrl.text.trim().isEmpty
                              ? staff.fullName
                              : nameCtrl.text.trim(),
                          jobTitle: staff.isAdmin ? staff.jobTitle : role,
                          isActive: staff.isAdmin ? true : active,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        _snack('Updated ${nameCtrl.text.trim()}.');
                      } catch (e) {
                        setDlg(() => saving = false);
                        _snack(e.toString(), error: true);
                      }
                    },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
  }

  Future<void> _showMarkAttendanceDialog(PosStaffMember staff) async {
    final timeCtrl = TextEditingController(text: _fmtTime(DateTime.now()));
    String status = 'On time';
    String shift = 'Shift A';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Mark Attendance — ${staff.fullName}',
              style: PosText.display(18, color: PosColors.ink)),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: _deco('Attendance Status'),
                  items: const ['On time', 'Late', 'Absent', 'Upcoming']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => status = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: timeCtrl,
                  decoration: _deco('Check-in Time (e.g., 10:05 AM)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: shift,
                  decoration: _deco('Shift'),
                  items: const ['Shift A', 'Shift B', 'Shift C']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => shift = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PosColors.sidebar),
              onPressed: () async {
                final today = _todayIsoDate();
                await widget.controller.saveStaffAttendance(
                  PosStaffAttendanceRecord(
                    id: '${staff.userId}_$today',
                    staffUserId: staff.userId,
                    attendanceDate: today,
                    checkInLabel:
                        status == 'Absent' ? '—' : timeCtrl.text.trim(),
                    status: status,
                    shiftName: shift,
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                _snack('Attendance updated for ${staff.fullName} ($status).');
              },
              child: const Text('Save Attendance'),
            ),
          ],
        ),
      ),
    );
    timeCtrl.dispose();
  }

  Future<void> _showEditPayrollDialog(PosStaffMember staff) async {
    final existing = _payrollFor(widget.controller, staff);
    final salaryCtrl = TextEditingController(
      text: (existing?.baseSalary ?? 0) > 0
          ? existing!.baseSalary.toStringAsFixed(0)
          : '',
    );
    final advanceCtrl = TextEditingController(
      text: (existing?.advanceAmount ?? 0) > 0
          ? existing!.advanceAmount.toStringAsFixed(0)
          : '0',
    );
    String status = existing?.status ?? 'Pending';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Payroll — ${staff.fullName}',
              style: PosText.display(18, color: PosColors.ink)),
          content: SizedBox(
            width: 370,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: salaryCtrl,
                  keyboardType: TextInputType.number,
                  decoration: _deco('Monthly Salary (₹)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: advanceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: _deco('Advance Pending (₹)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: _deco('Payout Status'),
                  items: const ['Paid', 'Processing', 'Pending']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => status = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PosColors.sidebar),
              onPressed: () async {
                final mk = _currentMonthKey();
                await widget.controller.saveStaffPayroll(
                  PosStaffPayrollRecord(
                    id: '${staff.userId}_$mk',
                    staffUserId: staff.userId,
                    monthKey: mk,
                    baseSalary: double.tryParse(salaryCtrl.text.trim()) ?? 0,
                    advanceAmount:
                        double.tryParse(advanceCtrl.text.trim()) ?? 0,
                    status: status,
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                _snack('Payroll updated for ${staff.fullName}.');
              },
              child: const Text('Save Payroll'),
            ),
          ],
        ),
      ),
    );
    salaryCtrl.dispose();
    advanceCtrl.dispose();
  }

  Future<void> _showAddLeaveDialog(PosController c) async {
    if (c.staffMembers.isEmpty) {
      _snack('Add a staff member first to record a leave request.');
      return;
    }
    PosStaffMember selected = c.staffMembers.first;
    final datesCtrl = TextEditingController(text: _todayDateLabel());
    final reasonCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Add Leave Request',
              style: PosText.display(18, color: PosColors.ink)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<PosStaffMember>(
                  initialValue: selected,
                  decoration: _deco('Staff Member'),
                  items: c.staffMembers
                      .map((m) =>
                          DropdownMenuItem(value: m, child: Text(m.fullName)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selected = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: datesCtrl,
                  decoration: _deco('Leave Dates (e.g., 2–3 Jan)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtrl,
                  decoration: _deco('Reason (e.g., Personal / Medical)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PosColors.sidebar),
              onPressed: () async {
                await c.saveStaffLeave(PosStaffLeaveRequest(
                  id: 'LV-${DateTime.now().millisecondsSinceEpoch}',
                  staffUserId: selected.userId,
                  staffName: selected.fullName,
                  staffRole: _normalizeRole(selected),
                  dateRangeLabel: datesCtrl.text.trim().isEmpty
                      ? _todayDateLabel()
                      : datesCtrl.text.trim(),
                  reason: reasonCtrl.text.trim().isEmpty
                      ? 'Personal'
                      : reasonCtrl.text.trim(),
                  status: 'Pending',
                  createdAt: DateTime.now(),
                ));
                if (ctx.mounted) Navigator.of(ctx).pop();
                _snack('Leave request recorded.');
              },
              child: const Text('Submit Request'),
            ),
          ],
        ),
      ),
    );
    datesCtrl.dispose();
    reasonCtrl.dispose();
  }

  Future<void> _showResetPasswordDialog(PosStaffMember staff) async {
    final pwCtrl = TextEditingController();
    bool submitting = false;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Reset Password — ${staff.fullName}',
              style: PosText.display(18, color: PosColors.ink)),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: pwCtrl,
                  decoration: _deco('New Password (min 6 chars)'),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!,
                      style: PosText.body(12, color: PosColors.dangerText)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PosColors.sidebar),
              onPressed: submitting
                  ? null
                  : () async {
                      if (pwCtrl.text.length < 6) {
                        setDlg(() =>
                            err = 'Password must be at least 6 characters.');
                        return;
                      }
                      setDlg(() => submitting = true);
                      try {
                        await widget.controller.resetStaffPassword(
                          userId: staff.userId,
                          newPassword: pwCtrl.text,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        _snack('Password updated for ${staff.email}.');
                      } catch (e) {
                        setDlg(() {
                          submitting = false;
                          err = e.toString();
                        });
                      }
                    },
              child: const Text('Update Password'),
            ),
          ],
        ),
      ),
    );
    pwCtrl.dispose();
  }

  Future<void> _toggleStaffActive(PosStaffMember staff) async {
    try {
      await widget.controller.updateStaffMember(
        userId: staff.userId,
        fullName: staff.fullName,
        jobTitle: staff.jobTitle,
        isActive: !staff.isActive,
      );
      _snack(staff.isActive
          ? '${staff.fullName} access disabled.'
          : '${staff.fullName} access enabled.');
    } catch (e) {
      _snack(e.toString(), error: true);
    }
  }

  Future<void> _confirmDeleteStaff(PosStaffMember staff) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Remove Staff?',
            style: PosText.display(18, color: PosColors.ink)),
        content: Text('Permanently delete ${staff.fullName} (${staff.email})?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PosColors.dangerText),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.controller.deleteStaffMember(userId: staff.userId);
      _snack('Deleted staff account ${staff.email}.');
    } catch (e) {
      _snack(e.toString(), error: true);
    }
  }

  Future<void> _showAddRoleDialog() async {
    final nameCtrl = TextEditingController();
    final permCtrl = TextEditingController(text: 'POS, Orders, Tables');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Add New Role',
            style: PosText.display(18, color: PosColors.ink)),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: _deco('Role Name (e.g., Host / Delivery Lead)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: permCtrl,
                decoration: _deco('Module Permissions'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PosColors.sidebar),
            onPressed: () {
              final n = nameCtrl.text.trim();
              if (n.isEmpty) return;
              setState(() {
                _roles.add(_RoleDef(
                  name: n,
                  permissions: permCtrl.text.trim().isEmpty
                      ? 'POS Terminal'
                      : permCtrl.text.trim(),
                  icon: Icons.badge_outlined,
                  accent: PosColors.emerald,
                ));
              });
              Navigator.of(ctx).pop();
              _snack('Role "$n" added!');
            },
            child: const Text('Add Role'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    permCtrl.dispose();
  }

  Future<void> _showFullScheduleDialog(PosController c) async {
    final activeStaff = c.staffMembers.where((s) => s.isActive).toList();
    final logs = c.loginLogs.take(8).toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.calendar_month_outlined,
                color: PosColors.emerald, size: 20),
            const SizedBox(width: 8),
            Text("Today's Shifts & Login Activity",
                style: PosText.display(18, color: PosColors.ink)),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('ACTIVE TEAM SCHEDULE (${activeStaff.length})',
                    style: PosText.body(11,
                        color: PosColors.emerald,
                        weight: FontWeight.w700,
                        letterSpacing: 1.0)),
                const SizedBox(height: 8),
                if (activeStaff.isEmpty)
                  Text('No active staff scheduled yet.',
                      style: PosText.body(12, color: PosColors.muted))
                else
                  for (var i = 0; i < activeStaff.length; i++)
                    Builder(builder: (_) {
                      final m = activeStaff[i];
                      final sh = _shiftForMember(m, i);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 7),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: PosColors.canvas,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: PosColors.borderLight),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m.fullName,
                                      style: PosText.body(12.5,
                                          color: PosColors.ink,
                                          weight: FontWeight.w600)),
                                  Text('${_normalizeRole(m)} • ${m.email}',
                                      style: PosText.body(11,
                                          color: PosColors.muted)),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(sh.shift,
                                    style: PosText.body(12,
                                        color: PosColors.emerald,
                                        weight: FontWeight.w700)),
                                Text(sh.timing,
                                    style: PosText.body(11,
                                        color: PosColors.body)),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                const SizedBox(height: 14),
                Text('RECENT LOGIN VERIFICATION LOGS',
                    style: PosText.body(11,
                        color: PosColors.emerald,
                        weight: FontWeight.w700,
                        letterSpacing: 1.0)),
                const SizedBox(height: 8),
                if (logs.isEmpty)
                  Text('No recent login attempts logged yet.',
                      style: PosText.body(12, color: PosColors.muted))
                else
                  for (final log in logs)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color:
                            log.allowed ? PosColors.canvas : PosColors.dangerBg,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${log.email} (${log.role.toUpperCase()}) • ${log.clientIp.isEmpty ? 'n/a' : log.clientIp}${log.distanceMeters != null ? ' • ${PosLocationService.formatDistance(log.distanceMeters!)}' : ''}',
                                  style: PosText.body(11.5,
                                      color: PosColors.ink,
                                      weight: FontWeight.w600),
                                ),
                                Text(log.reason,
                                    style: PosText.body(10.5,
                                        color: log.allowed
                                            ? PosColors.muted
                                            : PosColors.dangerText)),
                              ],
                            ),
                          ),
                          PosStatusBadge(
                              label: log.allowed ? 'Allowed' : 'Blocked'),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
        actions: [
          if (widget.onOpenSecuritySettings != null)
            TextButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                widget.onOpenSecuritySettings!();
              },
              icon: const Icon(Icons.wifi_lock_rounded, size: 16),
              label: const Text('Wi-Fi & GPS Security'),
            ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PosColors.sidebar),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Build
  // ──────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final allStaff = c.staffMembers;
    final q = widget.searchQuery.trim().toLowerCase();

    final filtered = allStaff.where((m) {
      final norm = _normalizeRole(m);
      if (_roleFilter != 'All' &&
          norm.toLowerCase() != _roleFilter.toLowerCase()) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${m.fullName} ${m.email} ${m.jobTitle} $norm'.toLowerCase();
        return hay.contains(q);
      }
      return true;
    }).toList();

    final totalPages = (filtered.length / _pageSize).ceil().clamp(1, 999);
    final safePage = _page.clamp(0, totalPages - 1);
    final pageItems =
        filtered.skip(safePage * _pageSize).take(_pageSize).toList();

    final onDutyCount = allStaff.where((s) => s.isActive).length;
    final cashierList =
        allStaff.where((s) => _normalizeRole(s) == 'Cashier').toList();
    final kitchenList =
        allStaff.where((s) => _normalizeRole(s) == 'Kitchen').toList();
    final distinctRoles = allStaff.map(_normalizeRole).toSet().length;
    final pendingLeavesCount =
        c.staffLeaves.where((l) => l.status == 'Pending').length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Row: 4 KPI Cards + Right-Aligned "+ Add New Staff" Button
          LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 1040;
            final addBtn = FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: PosColors.sidebar,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13)),
              ),
              onPressed: c.isAdmin ? () => _showAddStaffDialog() : null,
              icon: const Icon(Icons.add_rounded, size: 19),
              label: Text('Add New Staff',
                  style: PosText.body(13.5,
                      color: Colors.white, weight: FontWeight.w600)),
            );

            final kpis = [
              _staffKpiCard(
                icon: Icons.groups_outlined,
                accent: PosColors.emerald,
                label: 'Total Staff',
                value: '${allStaff.length}',
                subtext:
                    '${distinctRoles == 0 ? _roles.length : distinctRoles} roles',
              ),
              _staffKpiCard(
                icon: Icons.how_to_reg_outlined,
                accent: PosColors.successText,
                label: 'On Duty',
                value: '$onDutyCount',
                subtext: 'On shift now',
                showGreenDot: true,
              ),
              _staffKpiCard(
                icon: Icons.badge_outlined,
                accent: const Color(0xFFD69A2D),
                label: 'Cashiers',
                value: '${cashierList.length}',
                subtext:
                    '${cashierList.where((s) => s.isActive).length} on duty',
              ),
              _staffKpiCard(
                icon: Icons.restaurant_outlined,
                accent: const Color(0xFFE05A47),
                label: 'Kitchen',
                value: '${kitchenList.length}',
                subtext:
                    '${kitchenList.where((s) => s.isActive).length} on duty',
              ),
            ];

            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  for (var i = 0; i < kpis.length; i++) ...[
                    Expanded(child: kpis[i]),
                    const SizedBox(width: 12),
                  ],
                  const SizedBox(width: 4),
                  addBtn,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: kpis
                      .map((k) => SizedBox(
                            width: box.maxWidth < 560
                                ? box.maxWidth
                                : (box.maxWidth - 12) / 2,
                            child: k,
                          ))
                      .toList(),
                ),
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: addBtn),
              ],
            );
          }),
          const SizedBox(height: 14),
          // Main 2-Column Content matching the uploaded Staff & Roles dashboard pin-to-pin
          LayoutBuilder(builder: (context, box) {
            final isTwoCol = box.maxWidth >= 980;
            final leftColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Sub-Navigation Tab Bar: All Staff | Attendance | Shifts & Schedule | Roles & Permissions | Payroll | Leave Requests | Performance
                _subTabBar(pendingLeavesCount),
                const SizedBox(height: 12),
                _buildLeftTabBody(
                  c: c,
                  allStaff: allStaff,
                  totalCount: filtered.length,
                  pageItems: pageItems,
                  safePage: safePage,
                  totalPages: totalPages,
                ),
              ],
            );

            final rightColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _rolesAndPermissionsCard(c),
                const SizedBox(height: 16),
                _todaysShiftsCard(c),
              ],
            );

            if (isTwoCol) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: leftColumn),
                  const SizedBox(width: 16),
                  Expanded(flex: 3, child: rightColumn),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                leftColumn,
                const SizedBox(height: 16),
                rightColumn,
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _subTabBar(int pendingLeavesCount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: PosColors.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PosColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: _tabs.map((tab) {
                final sel = _activeTab == tab;
                final showBadge =
                    tab == 'Leave Requests' && pendingLeavesCount > 0;
                return InkWell(
                  onTap: () => setState(() => _activeTab = tab),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: sel ? PosColors.sidebar : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tab,
                          style: PosText.body(
                            12,
                            color: sel ? Colors.white : PosColors.ink,
                            weight: sel ? FontWeight.w600 : FontWeight.w500,
                          ),
                        ),
                        if (showBadge) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5.5, vertical: 1),
                            decoration: BoxDecoration(
                              color: PosColors.dangerText,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$pendingLeavesCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Filter by role',
            onSelected: (v) => setState(() {
              _roleFilter = v;
              _page = 0;
            }),
            itemBuilder: (_) => [
              'All',
              'Cashier',
              'Supervisor',
              'Kitchen',
              'Waiter',
              'Admin',
            ]
                .map((r) => PopupMenuItem(
                      value: r,
                      child: Row(
                        children: [
                          if (_roleFilter == r)
                            const Icon(Icons.check_rounded,
                                size: 15, color: PosColors.emerald)
                          else
                            const SizedBox(width: 15),
                          const SizedBox(width: 6),
                          Text(r == 'All' ? 'All Roles' : r),
                        ],
                      ),
                    ))
                .toList(),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: _roleFilter != 'All'
                    ? PosColors.tealSoft
                    : PosColors.canvas,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _roleFilter != 'All'
                      ? PosColors.emerald
                      : PosColors.border,
                ),
              ),
              child: const Icon(Icons.filter_alt_outlined,
                  size: 16, color: PosColors.emerald),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftTabBody({
    required PosController c,
    required List<PosStaffMember> allStaff,
    required int totalCount,
    required List<PosStaffMember> pageItems,
    required int safePage,
    required int totalPages,
  }) {
    if (_activeTab == 'Attendance') {
      return _attendanceTodayCard(c, allStaff, expanded: true);
    }
    if (_activeTab == 'Shifts & Schedule') {
      return _shiftsOverviewCard(c, allStaff, expanded: true);
    }
    if (_activeTab == 'Roles & Permissions') {
      return _rolesAndPermissionsCard(c);
    }
    if (_activeTab == 'Payroll') {
      return _payrollCard(c, allStaff, expanded: true);
    }
    if (_activeTab == 'Leave Requests' || _activeTab == 'Performance') {
      return _leaveAndPerformanceCard(c, allStaff, expanded: true);
    }

    // Default "All Staff" unified dashboard matching the uploaded image pin-to-pin!
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _allStaffCard(
          c: c,
          totalCount: totalCount,
          pageItems: pageItems,
          safePage: safePage,
          totalPages: totalPages,
        ),
        const SizedBox(height: 14),
        // Row 1 below All Staff: Attendance Today + Shifts
        LayoutBuilder(builder: (context, rowBox) {
          if (rowBox.maxWidth >= 700) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _attendanceTodayCard(c, allStaff)),
                const SizedBox(width: 14),
                Expanded(child: _shiftsOverviewCard(c, allStaff)),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _attendanceTodayCard(c, allStaff),
              const SizedBox(height: 14),
              _shiftsOverviewCard(c, allStaff),
            ],
          );
        }),
        const SizedBox(height: 14),
        // Row 2 at bottom: Payroll + Leave & Performance
        LayoutBuilder(builder: (context, rowBox) {
          if (rowBox.maxWidth >= 700) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _payrollCard(c, allStaff)),
                const SizedBox(width: 14),
                Expanded(child: _leaveAndPerformanceCard(c, allStaff)),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _payrollCard(c, allStaff),
              const SizedBox(height: 14),
              _leaveAndPerformanceCard(c, allStaff),
            ],
          );
        }),
      ],
    );
  }

  Widget _staffKpiCard({
    required IconData icon,
    required Color accent,
    required String label,
    required String value,
    required String subtext,
    bool showGreenDot = false,
  }) =>
      PosCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.16),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.body(11.5,
                          color: PosColors.body, weight: FontWeight.w500)),
                  Text(value,
                      style: PosText.display(24,
                          color: PosColors.ink, weight: FontWeight.w700)),
                  Row(
                    children: [
                      if (showGreenDot) ...[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: PosColors.successText,
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Expanded(
                        child: Text(
                          subtext,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosText.body(
                            11,
                            color: showGreenDot
                                ? PosColors.successText
                                : PosColors.muted,
                            weight: FontWeight.w500,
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
      );

  // ──────────────────────────────────────────────────────────────────────────
  // 1. All Staff Table Card
  // ──────────────────────────────────────────────────────────────────────────
  Widget _allStaffCard({
    required PosController c,
    required int totalCount,
    required List<PosStaffMember> pageItems,
    required int safePage,
    required int totalPages,
  }) {
    return PosCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('All Staff',
                  style: PosText.display(18,
                      color: PosColors.ink, weight: FontWeight.w600)),
              const SizedBox(width: 10),
              Text(
                _roleFilter == 'All'
                    ? '$totalCount members'
                    : '$totalCount $_roleFilter member(s)',
                style: PosText.body(12,
                    color: PosColors.muted, weight: FontWeight.w500),
              ),
              const Spacer(),
              if (_roleFilter != 'All')
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: PosColors.emerald,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => setState(() => _roleFilter = 'All'),
                  child: const Text('Clear Filter',
                      style: TextStyle(fontSize: 11.5)),
                ),
              IconButton(
                tooltip: 'Wi-Fi & GPS Staff Login Security',
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                onPressed: widget.onOpenSecuritySettings ??
                    () => _showFullScheduleDialog(c),
                icon: const Icon(Icons.filter_alt_outlined,
                    color: PosColors.emerald),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (pageItems.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 34),
              alignment: Alignment.center,
              child: Column(
                children: [
                  const Icon(Icons.people_outline_rounded,
                      size: 34, color: PosColors.muted),
                  const SizedBox(height: 8),
                  Text('No staff members found.',
                      style: PosText.body(13,
                          color: PosColors.body, weight: FontWeight.w600)),
                  Text('Tap "+ Add New Staff" to add team logins.',
                      style: PosText.body(11.5, color: PosColors.muted)),
                ],
              ),
            )
          else
            LayoutBuilder(builder: (context, tableBox) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: math.max(tableBox.maxWidth, 660),
                  ),
                  child: DataTable(
                    showCheckboxColumn: false,
                    headingRowHeight: 36,
                    dataRowMinHeight: 54,
                    dataRowMaxHeight: 60,
                    horizontalMargin: 6,
                    columnSpacing: 14,
                    dividerThickness: 0.6,
                    headingTextStyle: PosText.body(11.5,
                        color: PosColors.muted, weight: FontWeight.w600),
                    columns: const [
                      DataColumn(label: Text('Staff')),
                      DataColumn(label: Text('Role')),
                      DataColumn(label: Text('Email')),
                      DataColumn(label: Text('Shift Timing')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Access')),
                      DataColumn(label: Text('')),
                    ],
                    rows: List.generate(pageItems.length, (i) {
                      final m = pageItems[i];
                      final globalIdx = safePage * _pageSize + i;
                      final role = _normalizeRole(m);
                      final rc = _roleColors(role);
                      final sh = _shiftForMember(m, globalIdx);
                      final empCode =
                          'EMP-${(globalIdx + 1).toString().padLeft(3, '0')}';

                      return DataRow(
                        cells: [
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor:
                                      m.isAdmin ? PosColors.sidebar : rc.bg,
                                  child: Text(
                                    m.fullName.isNotEmpty
                                        ? m.fullName[0].toUpperCase()
                                        : 'S',
                                    style: PosText.body(
                                      12,
                                      color: m.isAdmin ? Colors.white : rc.fg,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(m.fullName,
                                        style: PosText.body(12.5,
                                            color: PosColors.ink,
                                            weight: FontWeight.w600)),
                                    Text('$empCode • ${_joinedLabel(m.createdAt)}',
                                        style: PosText.body(10.5,
                                            color: PosColors.muted)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: rc.bg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(role,
                                  style: PosText.body(11,
                                      color: rc.fg, weight: FontWeight.w600)),
                            ),
                          ),
                          DataCell(
                            Text(m.email,
                                style: PosText.body(11.5,
                                    color: PosColors.ink,
                                    weight: FontWeight.w500)),
                          ),
                          DataCell(
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(sh.shift,
                                    style: PosText.body(11.5,
                                        color: PosColors.ink,
                                        weight: FontWeight.w600)),
                                Text(sh.timing,
                                    style: PosText.body(10.5,
                                        color: PosColors.muted)),
                              ],
                            ),
                          ),
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6.5,
                                  height: 6.5,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: m.isActive
                                        ? PosColors.successText
                                        : PosColors.muted,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  m.isActive ? 'Online' : 'Offline',
                                  style: PosText.body(
                                    11.5,
                                    color: m.isActive
                                        ? PosColors.successText
                                        : PosColors.muted,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            Transform.scale(
                              scale: 0.78,
                              child: Switch(
                                value: m.isActive,
                                activeTrackColor: PosColors.emerald,
                                onChanged: (c.isAdmin && !m.isAdmin)
                                    ? (_) => _toggleStaffActive(m)
                                    : null,
                              ),
                            ),
                          ),
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (c.isAdmin)
                                  IconButton(
                                    tooltip: 'Edit staff',
                                    iconSize: 16,
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _showEditStaffDialog(m),
                                    icon: const Icon(Icons.edit_outlined,
                                        color: PosColors.emerald),
                                  ),
                                if (c.isAdmin && !m.isAdmin)
                                  PopupMenuButton<String>(
                                    tooltip: 'More options',
                                    icon: const Icon(Icons.more_horiz_rounded,
                                        size: 17, color: PosColors.body),
                                    onSelected: (v) {
                                      if (v == 'edit') _showEditStaffDialog(m);
                                      if (v == 'att') {
                                        _showMarkAttendanceDialog(m);
                                      }
                                      if (v == 'pay') _showEditPayrollDialog(m);
                                      if (v == 'pw') {
                                        _showResetPasswordDialog(m);
                                      }
                                      if (v == 'toggle') _toggleStaffActive(m);
                                      if (v == 'del') _confirmDeleteStaff(m);
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Edit Member')),
                                      const PopupMenuItem(
                                          value: 'att',
                                          child: Text('Mark Attendance')),
                                      const PopupMenuItem(
                                          value: 'pay',
                                          child: Text('Update Payroll')),
                                      const PopupMenuItem(
                                          value: 'pw',
                                          child: Text('Reset Password')),
                                      PopupMenuItem(
                                        value: 'toggle',
                                        child: Text(m.isActive
                                            ? 'Disable Access'
                                            : 'Enable Access'),
                                      ),
                                      const PopupMenuItem(
                                        value: 'del',
                                        child: Text('Delete Staff',
                                            style: TextStyle(
                                                color: PosColors.dangerText)),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              );
            }),
          const Divider(height: 18, color: PosColors.borderLight),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Showing ${pageItems.length} of $totalCount staff',
                style: PosText.body(11.5, color: PosColors.muted),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: safePage > 0
                        ? () => setState(() => _page = safePage - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded, size: 17),
                  ),
                  for (var p = 0; p < totalPages; p++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: InkWell(
                        onTap: () => setState(() => _page = p),
                        borderRadius: BorderRadius.circular(7),
                        child: Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: p == safePage
                                ? PosColors.sidebar
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            '${p + 1}',
                            style: PosText.body(
                              11.5,
                              color:
                                  p == safePage ? Colors.white : PosColors.ink,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: safePage < totalPages - 1
                        ? () => setState(() => _page = safePage + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded, size: 17),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // 2. Attendance Today Card (Bottom-Left Top)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _attendanceTodayCard(
    PosController c,
    List<PosStaffMember> staff, {
    bool expanded = false,
  }) {
    int present = 0;
    int late = 0;
    int absent = 0;
    for (var i = 0; i < staff.length; i++) {
      final st = _attendanceFor(c, staff[i], i).status;
      if (st == 'On time') present++;
      if (st == 'Late') late++;
      if (st == 'Absent') absent++;
    }

    final displayStaff = expanded ? staff : staff.take(3).toList();

    return PosCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Attendance Today',
                        style: PosText.display(16.5,
                            color: PosColors.ink, weight: FontWeight.w600)),
                    Text(_todayDateLabel(),
                        style: PosText.body(11, color: PosColors.muted)),
                  ],
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: PosColors.emerald,
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => setState(
                    () => _activeTab = expanded ? 'All Staff' : 'Attendance'),
                child: Text(expanded ? '← Back to All' : 'View Report →',
                    style: PosText.body(11.5,
                        color: PosColors.emerald, weight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // 3 Attendance Counters: Present | Late | Absent
          Row(
            children: [
              Expanded(
                child: _attMiniStat(Icons.person_outline_rounded, 'Present',
                    '$present', PosColors.successText),
              ),
              Expanded(
                child: _attMiniStat(Icons.schedule_rounded, 'Late', '$late',
                    PosColors.warningText),
              ),
              Expanded(
                child: _attMiniStat(Icons.person_off_outlined, 'Absent',
                    '$absent', PosColors.dangerText),
              ),
            ],
          ),
          const Divider(height: 18, color: PosColors.borderLight),
          if (displayStaff.isEmpty)
            Text('Add staff accounts to track daily attendance.',
                style: PosText.body(12, color: PosColors.muted))
          else
            for (var i = 0; i < displayStaff.length; i++)
              Builder(builder: (_) {
                final m = displayStaff[i];
                final att = _attendanceFor(c, m, i);
                final role = _normalizeRole(m);
                final rc = _roleColors(role);
                final stBg = att.status == 'On time'
                    ? PosColors.successBg
                    : (att.status == 'Late'
                        ? PosColors.warningBg
                        : (att.status == 'Absent'
                            ? PosColors.dangerBg
                            : PosColors.neutralBg));
                final stFg = att.status == 'On time'
                    ? PosColors.successText
                    : (att.status == 'Late'
                        ? PosColors.warningText
                        : (att.status == 'Absent'
                            ? PosColors.dangerText
                            : PosColors.neutralText));
                return InkWell(
                  onTap:
                      c.isAdmin ? () => _showMarkAttendanceDialog(m) : null,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 13,
                          backgroundColor: rc.bg,
                          child: Text(
                            m.fullName.isNotEmpty
                                ? m.fullName[0].toUpperCase()
                                : 'S',
                            style: PosText.body(10.5,
                                color: rc.fg, weight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(m.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PosText.body(12,
                                  color: PosColors.ink,
                                  weight: FontWeight.w600)),
                        ),
                        Text(att.checkIn,
                            style: PosText.body(11, color: PosColors.muted)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: stBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(att.status,
                              style: PosText.body(10,
                                  color: stFg, weight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                );
              }),
        ],
      ),
    );
  }

  Widget _attMiniStat(IconData icon, String label, String val, Color color) =>
      Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.14),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosText.body(10.5, color: PosColors.muted)),
                Text(val,
                    style: PosText.body(14,
                        color: PosColors.ink, weight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      );

  // ──────────────────────────────────────────────────────────────────────────
  // 3. Shifts Overview Card (Bottom-Center Top)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _shiftsOverviewCard(
    PosController c,
    List<PosStaffMember> staff, {
    bool expanded = false,
  }) {
    final active = staff.where((s) => s.isActive).toList();
    final shiftA = <PosStaffMember>[];
    final shiftB = <PosStaffMember>[];
    for (var i = 0; i < active.length; i++) {
      if (i.isEven) {
        shiftA.add(active[i]);
      } else {
        shiftB.add(active[i]);
      }
    }

    return PosCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Shifts',
                    style: PosText.display(16.5,
                        color: PosColors.ink, weight: FontWeight.w600)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: PosColors.emerald,
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => setState(() => _activeTab =
                    expanded ? 'All Staff' : 'Shifts & Schedule'),
                child: Text(expanded ? '← Back to All' : 'This Week →',
                    style: PosText.body(11.5,
                        color: PosColors.emerald, weight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _shiftPreviewRow(
            title: 'Morning Shift A',
            time: '10:00 AM – 6:00 PM',
            detail: '${shiftA.length} staff • Counter',
            members: shiftA,
            badge: 'In Progress',
            badgeBg: PosColors.successBg,
            badgeFg: PosColors.successText,
          ),
          const Divider(height: 16, color: PosColors.borderLight),
          _shiftPreviewRow(
            title: 'Evening Shift B',
            time: '4:00 PM – 11:00 PM',
            detail: '${shiftB.length} staff • Dinner Service',
            members: shiftB,
            badge: 'Upcoming',
            badgeBg: PosColors.infoBg,
            badgeFg: PosColors.infoText,
          ),
          const Divider(height: 16, color: PosColors.borderLight),
          _shiftPreviewRow(
            title: 'Night Shift C',
            time: '11:00 PM – 7:00 AM',
            detail: 'Closing, Count Cash',
            members: active.take(2).toList(),
            badge: 'Scheduled',
            badgeBg: PosColors.neutralBg,
            badgeFg: PosColors.neutralText,
          ),
        ],
      ),
    );
  }

  Widget _shiftPreviewRow({
    required String title,
    required String time,
    required String detail,
    required List<PosStaffMember> members,
    required String badge,
    required Color badgeBg,
    required Color badgeFg,
  }) =>
      Row(
        children: [
          _avatarStack(members),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosText.body(12.5,
                        color: PosColors.ink, weight: FontWeight.w600)),
                Text('$time • $detail',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosText.body(10.5, color: PosColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(badge,
                style: PosText.body(10.5,
                    color: badgeFg, weight: FontWeight.w600)),
          ),
        ],
      );

  Widget _avatarStack(List<PosStaffMember> members) {
    final shown = members.take(2).toList();
    if (shown.isEmpty) {
      return CircleAvatar(
        radius: 13,
        backgroundColor: PosColors.tealSoft,
        child: const Icon(Icons.person_outline,
            size: 14, color: PosColors.emerald),
      );
    }
    return SizedBox(
      width: shown.length == 1 ? 26 : 40,
      height: 26,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * 14.0,
              child: CircleAvatar(
                radius: 13,
                backgroundColor: Colors.white,
                child: CircleAvatar(
                  radius: 11.5,
                  backgroundColor:
                      i == 0 ? PosColors.sidebar : PosColors.emeraldLight,
                  child: Text(
                    shown[i].fullName.isNotEmpty
                        ? shown[i].fullName[0].toUpperCase()
                        : 'S',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // 4. Payroll Card (Bottom-Left)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _payrollCard(
    PosController c,
    List<PosStaffMember> staff, {
    bool expanded = false,
  }) {
    final mk = _currentMonthKey();
    final monthPay =
        c.staffPayroll.where((p) => p.monthKey == mk).toList();
    final totalPayroll =
        monthPay.fold<double>(0, (s, p) => s + p.baseSalary);
    final advancePending =
        monthPay.fold<double>(0, (s, p) => s + p.advanceAmount);
    final advanceReqs = monthPay.where((p) => p.advanceAmount > 0).length;
    final pendingApprovals =
        monthPay.where((p) => p.status != 'Paid').length;

    final displayStaff = expanded ? staff : staff.take(3).toList();

    return PosCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Payroll',
                    style: PosText.display(16.5,
                        color: PosColors.ink, weight: FontWeight.w600)),
              ),
              Text('${_currentMonthLabel()} • ',
                  style: PosText.body(11, color: PosColors.muted)),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: PosColors.emerald,
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => setState(
                    () => _activeTab = expanded ? 'All Staff' : 'Payroll'),
                child: Text(expanded ? '← Back to All' : 'View All →',
                    style: PosText.body(11.5,
                        color: PosColors.emerald, weight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // 3 Soft Pastel Summary Tiles matching the uploaded mockup
          Row(
            children: [
              Expanded(
                child: _payrollPillTile(
                  bg: PosColors.tealSoft.withValues(alpha: 0.7),
                  title: 'Total Payroll',
                  value: '₹${totalPayroll.toStringAsFixed(0)}',
                  sub: '${staff.length} staff',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _payrollPillTile(
                  bg: PosColors.warningBg.withValues(alpha: 0.8),
                  title: 'Advance Pending',
                  value: '₹${advancePending.toStringAsFixed(0)}',
                  sub: '$advanceReqs request(s)',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _payrollPillTile(
                  bg: PosColors.dangerBg.withValues(alpha: 0.75),
                  title: 'Pending Approvals',
                  value: '$pendingApprovals Due',
                  sub: _currentMonthLabel(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (displayStaff.isEmpty)
            Text('Add staff to record monthly payroll & advances.',
                style: PosText.body(12, color: PosColors.muted))
          else
            for (final m in displayStaff)
              Builder(builder: (_) {
                final rec = _payrollFor(c, m);
                final status = rec?.status ?? 'Pending';
                final role = _normalizeRole(m);
                final rc = _roleColors(role);
                final stBg = status == 'Paid'
                    ? PosColors.successBg
                    : (status == 'Processing'
                        ? PosColors.warningBg
                        : PosColors.neutralBg);
                final stFg = status == 'Paid'
                    ? PosColors.successText
                    : (status == 'Processing'
                        ? PosColors.warningText
                        : PosColors.neutralText);
                return InkWell(
                  onTap: c.isAdmin ? () => _showEditPayrollDialog(m) : null,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 13,
                          backgroundColor: rc.bg,
                          child: Text(
                            m.fullName.isNotEmpty
                                ? m.fullName[0].toUpperCase()
                                : 'S',
                            style: PosText.body(10.5,
                                color: rc.fg, weight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(m.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PosText.body(12,
                                  color: PosColors.ink,
                                  weight: FontWeight.w600)),
                        ),
                        Text(role,
                            style: PosText.body(11, color: PosColors.muted)),
                        const SizedBox(width: 10),
                        Text(
                          rec != null && rec.baseSalary > 0
                              ? '₹${rec.baseSalary.toStringAsFixed(0)}'
                              : 'Set ₹',
                          style: PosText.body(11.5,
                              color: PosColors.ink, weight: FontWeight.w700),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: stBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(status,
                              style: PosText.body(10,
                                  color: stFg, weight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                );
              }),
        ],
      ),
    );
  }

  Widget _payrollPillTile({
    required Color bg,
    required String title,
    required String value,
    required String sub,
  }) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PosText.body(9.5,
                    color: PosColors.body, weight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PosText.body(13,
                    color: PosColors.ink, weight: FontWeight.w800)),
            Text(sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PosText.body(9.5, color: PosColors.muted)),
          ],
        ),
      );

  // ──────────────────────────────────────────────────────────────────────────
  // 5. Leave & Performance Card (Bottom-Center)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _leaveAndPerformanceCard(
    PosController c,
    List<PosStaffMember> staff, {
    bool expanded = false,
  }) {
    final leaves = expanded
        ? c.staffLeaves
        : c.staffLeaves.take(3).toList();
    final pendingCount =
        c.staffLeaves.where((l) => l.status == 'Pending').length;
    final topStaff = staff.where((s) => s.isActive).take(expanded ? 8 : 3).toList();

    return PosCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text('Leave & Performance',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosText.display(16,
                              color: PosColors.ink, weight: FontWeight.w600)),
                    ),
                    if (pendingCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: PosColors.dangerText,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$pendingCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (c.isAdmin)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: PosColors.emerald,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => _showAddLeaveDialog(c),
                  icon: const Icon(Icons.add_rounded, size: 14),
                  label: Text('Add Leave',
                      style: PosText.body(11,
                          color: PosColors.emerald, weight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, splitBox) {
            final leavesCol = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (leaves.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: PosColors.canvas,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'No leave requests yet. Tap "+ Add Leave" to log one.',
                      style: PosText.body(11, color: PosColors.muted),
                    ),
                  )
                else
                  for (final lv in leaves)
                    InkWell(
                      onTap: c.isAdmin
                          ? () {
                              final next = lv.status == 'Pending'
                                  ? 'Approved'
                                  : 'Pending';
                              c.saveStaffLeave(PosStaffLeaveRequest(
                                id: lv.id,
                                staffUserId: lv.staffUserId,
                                staffName: lv.staffName,
                                staffRole: lv.staffRole,
                                dateRangeLabel: lv.dateRangeLabel,
                                reason: lv.reason,
                                status: next,
                                createdAt: lv.createdAt,
                              ));
                              _snack('${lv.staffName} leave marked $next.');
                            }
                          : null,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${lv.staffName} • ${lv.staffRole}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: PosText.body(11.5,
                                          color: PosColors.ink,
                                          weight: FontWeight.w600)),
                                  Text('${lv.dateRangeLabel} • ${lv.reason}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: PosText.body(10,
                                          color: PosColors.muted)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: lv.status == 'Approved'
                                    ? PosColors.successBg
                                    : PosColors.warningBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                lv.status,
                                style: PosText.body(
                                  9.5,
                                  color: lv.status == 'Approved'
                                      ? PosColors.successText
                                      : PosColors.warningText,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            );

            final perfCol = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Top Performers',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosText.body(11.5,
                              color: PosColors.ink, weight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 6),
                    Text('This Month',
                        style: PosText.body(10, color: PosColors.muted)),
                  ],
                ),
                const SizedBox(height: 8),
                if (topStaff.isEmpty)
                  Text('No active team members yet.',
                      style: PosText.body(11, color: PosColors.muted))
                else
                  for (var i = 0; i < topStaff.length; i++)
                    Builder(builder: (_) {
                      final m = topStaff[i];
                      final score = (98 - i * 3).clamp(80, 99);
                      final role = _normalizeRole(m);
                      final rc = _roleColors(role);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 11,
                              backgroundColor: rc.bg,
                              child: Text(
                                m.fullName.isNotEmpty
                                    ? m.fullName[0].toUpperCase()
                                    : 'S',
                                style: PosText.body(9.5,
                                    color: rc.fg, weight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(m.fullName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: PosText.body(11,
                                                color: PosColors.ink,
                                                weight: FontWeight.w600)),
                                      ),
                                      Text('$score%',
                                          style: PosText.body(10.5,
                                              color: PosColors.emerald,
                                              weight: FontWeight.w700)),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: score / 100.0,
                                      minHeight: 4.5,
                                      backgroundColor: PosColors.borderLight,
                                      color: PosColors.emerald,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
              ],
            );

            if (splitBox.maxWidth >= 340) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: leavesCol),
                  Container(
                    width: 1,
                    height: 110,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: PosColors.borderLight,
                  ),
                  Expanded(child: perfCol),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                leavesCol,
                const Divider(height: 20, color: PosColors.borderLight),
                perfCol,
              ],
            );
          }),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Right Top Card: Roles & Permissions
  // ──────────────────────────────────────────────────────────────────────────
  Widget _rolesAndPermissionsCard(PosController c) => PosCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Roles & Permissions',
                      style: PosText.display(18,
                          color: PosColors.ink, weight: FontWeight.w600)),
                ),
                IconButton(
                  tooltip: 'Show all roles',
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() {
                    _roleFilter = 'All';
                    _activeTab = 'All Staff';
                    _page = 0;
                  }),
                  icon: const Icon(Icons.open_in_new_rounded,
                      color: PosColors.emerald),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final r in _roles)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () => setState(() {
                    _roleFilter = _roleFilter == r.name ? 'All' : r.name;
                    _activeTab = 'All Staff';
                    _page = 0;
                  }),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                      color: _roleFilter == r.name
                          ? PosColors.tealSoft.withValues(alpha: 0.7)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _roleFilter == r.name
                            ? PosColors.tealBorder
                            : PosColors.borderLight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: r.accent.withValues(alpha: 0.16),
                          ),
                          child: Icon(r.icon, size: 18, color: r.accent),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.name,
                                  style: PosText.body(13,
                                      color: PosColors.ink,
                                      weight: FontWeight.w600)),
                              Text(r.permissions,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: PosText.body(11,
                                      color: PosColors.muted)),
                            ],
                          ),
                        ),
                        if (c.isAdmin)
                          IconButton(
                            tooltip: 'Add ${r.name}',
                            iconSize: 16,
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                _showAddStaffDialog(preselectedRole: r.name),
                            icon: const Icon(Icons.edit_outlined,
                                color: PosColors.emerald),
                          ),
                        const Icon(Icons.chevron_right_rounded,
                            size: 18, color: PosColors.muted),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: PosColors.ink,
                side: const BorderSide(color: PosColors.border),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11)),
              ),
              onPressed: c.isAdmin ? _showAddRoleDialog : null,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text('Add New Role',
                  style: PosText.body(12.5,
                      color: PosColors.ink, weight: FontWeight.w600)),
            ),
          ],
        ),
      );

  // ──────────────────────────────────────────────────────────────────────────
  // Right Bottom Card: Today's Shifts Dark Banner
  // ──────────────────────────────────────────────────────────────────────────
  Widget _todaysShiftsCard(PosController c) {
    final active = c.staffMembers.where((s) => s.isActive).toList();
    final shiftA = <PosStaffMember>[];
    final shiftB = <PosStaffMember>[];
    for (var i = 0; i < active.length; i++) {
      if (i.isEven) {
        shiftA.add(active[i]);
      } else {
        shiftB.add(active[i]);
      }
    }

    return PosIllustratedBanner(
      padding: const EdgeInsets.all(18),
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text("Today's Shifts",
                    style: PosText.display(18,
                        color: Colors.white, weight: FontWeight.w600)),
              ),
              Text(
                _todayDateLabel(),
                style: PosText.body(11,
                    color: Colors.white.withValues(alpha: 0.85)),
              ),
              const SizedBox(width: 6),
              Icon(Icons.calendar_today_outlined,
                  size: 14, color: PosColors.goldLight),
            ],
          ),
          const SizedBox(height: 16),
          _shiftRow(
            time: '10:00 AM',
            shiftName: 'Shift A',
            members: shiftA,
            subtitle: '${shiftA.length} staff • Counter, Kitchen',
            badge: 'In Progress',
            badgeColor: const Color(0xFF1F9D6D),
          ),
          const SizedBox(height: 14),
          _shiftRow(
            time: '4:00 PM',
            shiftName: 'Shift B',
            members: shiftB,
            subtitle: '${shiftB.length} staff • Dinner Service',
            badge: 'Upcoming',
            badgeColor: const Color(0xFF1A7F76),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              SizedBox(
                width: 66,
                child: Text('11:00 PM',
                    style: PosText.body(11,
                        color: Colors.white.withValues(alpha: 0.78))),
              ),
              SizedBox(
                width: 52,
                child: Text('Close',
                    style: PosText.body(12,
                        color: Colors.white, weight: FontWeight.w600)),
              ),
              const Icon(Icons.nightlight_round,
                  size: 14, color: PosColors.goldLight),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Store closes • Count cash',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosText.body(11.5,
                        color: Colors.white.withValues(alpha: 0.88))),
              ),
            ],
          ),
          const SizedBox(height: 18),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.black.withValues(alpha: 0.18),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: () => _showFullScheduleDialog(c),
            child: Text('View Full Schedule  →',
                style: PosText.body(12.5,
                    color: Colors.white, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _shiftRow({
    required String time,
    required String shiftName,
    required List<PosStaffMember> members,
    required String subtitle,
    required String badge,
    required Color badgeColor,
  }) {
    final leadName = members.isNotEmpty
        ? members.first.fullName.split(' ').first
        : 'Unassigned';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 66,
          child: Text(time,
              style: PosText.body(11,
                  color: Colors.white.withValues(alpha: 0.78))),
        ),
        SizedBox(
          width: 52,
          child: Text(shiftName,
              style: PosText.body(12,
                  color: Colors.white, weight: FontWeight.w600)),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (members.isNotEmpty) ...[
                    SizedBox(
                      width: math.min(members.length, 3) * 16.0 + 10,
                      height: 24,
                      child: Stack(
                        children: [
                          for (var i = 0; i < math.min(members.length, 3); i++)
                            Positioned(
                              left: i * 14.0,
                              child: CircleAvatar(
                                radius: 11,
                                backgroundColor: PosColors.goldLight,
                                child: CircleAvatar(
                                  radius: 10,
                                  backgroundColor: PosColors.sidebar,
                                  child: Text(
                                    members[i].fullName.isNotEmpty
                                        ? members[i].fullName[0].toUpperCase()
                                        : 'S',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(leadName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PosText.body(12.5,
                            color: Colors.white, weight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosText.body(10.5,
                      color: Colors.white.withValues(alpha: 0.78))),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(badge,
              style: PosText.body(10.5,
                  color: Colors.white, weight: FontWeight.w600)),
        ),
      ],
    );
  }

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        labelStyle: PosText.body(12, color: PosColors.muted),
        filled: true,
        fillColor: PosColors.canvas,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: PosColors.border),
        ),
      );
}
