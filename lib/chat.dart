import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import 'brand.dart';
import 'pc/session.dart';
import 'pc/widgets.dart';
import 'voice/call.dart';
import 'voice/panel.dart';

class Chat extends StatefulWidget {
  const Chat({
    super.key,
    required this.pc,
    required this.pickFiles,
    required this.call,
    required this.onCall,
    required this.switchTheme,
  });
  final Future<List<XFile>> Function() pickFiles;
  final Call? call;
  final PcSession pc;
  final VoidCallback onCall;
  final ValueChanged<bool> switchTheme;
  @override
  State<Chat> createState() => _ChatState();
}

typedef _Draft = ({String text, List<XFile> files});

class _ChatState extends State<Chat> {
  final draft = TextEditingController();
  final focus = FocusNode();
  final files = <XFile>[];
  final saved = <_Draft>[];

  @override
  void dispose() {
    draft.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> attach() async {
    try {
      final picked = await widget.pickFiles();
      if (mounted) setState(() => files.addAll(picked));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not select files. Try again.')),
        );
      }
    }
  }

  Future<void> send() async {
    final text = draft.text;
    final attachments = List<XFile>.of(files);
    if (await widget.pc.send(text, attachments) && mounted) {
      if (draft.text == text) draft.clear();
      setState(() => files.removeWhere(attachments.contains));
    }
  }

  void insert(String text) {
    final prefix = draft.text.isEmpty ? '' : '\n';
    draft.text += prefix + text;
    draft.selection = TextSelection.collapsed(offset: draft.text.length);
    focus.requestFocus();
  }

  void swapDraft([_Draft? next]) {
    focus.unfocus();
    setState(() {
      if (next != null) saved.remove(next);
      if (draft.text.trim().isNotEmpty || files.isNotEmpty) {
        saved.insert(0, (text: draft.text, files: List.of(files)));
      }
      draft.text = next?.text ?? '';
      files
        ..clear()
        ..addAll(next?.files ?? []);
    });
  }

  Widget drawer(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Drawer(
      child: SafeArea(
        child: Builder(
          builder: (inside) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 12, 20),
                child: Row(
                  children: [
                    const NexMark(size: 42),
                    const SizedBox(width: 10),
                    Text(
                      'Nex',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Close menu',
                      onPressed: () => Navigator.pop(inside),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: FilledButton.icon(
                  onPressed: () {
                    swapDraft();
                    widget.pc.clearTranscript();
                    Navigator.pop(inside);
                  },
                  icon: const Icon(Icons.edit_square),
                  label: Text(
                    widget.pc.paired ? 'Clear local chat' : 'New chat',
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 32, 20, 8),
                child: Text(
                  'SESSION DRAFTS',
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.6,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              Expanded(
                child: saved.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 10,
                        ),
                        child: Text('Saved drafts stay here for this session.'),
                      )
                    : ListView(
                        children: [
                          for (final item in saved)
                            ListTile(
                              leading: const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 18,
                              ),
                              title: Text(
                                item.text.trim().isEmpty
                                    ? item.files.first.name
                                    : item.text,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () {
                                swapDraft(item);
                                Navigator.pop(inside);
                              },
                              trailing: IconButton(
                                tooltip: 'Delete draft',
                                icon: const Icon(Icons.delete_outline_rounded),
                                onPressed: () =>
                                    setState(() => saved.remove(item)),
                              ),
                            ),
                        ],
                      ),
              ),
              const Divider(),
              if (widget.call case final call?)
                ListTile(
                  leading: const Icon(Icons.fingerprint),
                  title: const Text('Voice & identity'),
                  onTap: () {
                    Navigator.pop(inside);
                    showSettings(context, call);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.laptop_mac_outlined),
                title: Text(widget.pc.paired ? 'Disconnect PC' : 'Connect PC'),
                subtitle: Text(widget.pc.status),
                onTap: () {
                  Navigator.pop(inside);
                  if (widget.pc.paired) {
                    widget.pc.disconnect();
                  } else {
                    pairPc(context, widget.pc);
                  }
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('Dark mode'),
                value: dark,
                onChanged: (_) => widget.switchTheme(dark),
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final call = widget.call;
    final pc = widget.pc;
    return Scaffold(
      drawer: drawer(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        centerTitle: false,
        titleSpacing: 0,
        leading: Builder(
          builder: (ctx) => IconButton(
            tooltip: 'Menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () {
              focus.unfocus();
              Scaffold.of(ctx).openDrawer();
            },
          ),
        ),
        title: Text(
          'Nex',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
          ),
        ),
        actions: [
          if (call != null)
            TextButton.icon(
              onPressed: () => showSettings(context, call),
              icon: Icon(
                call.verified ? Icons.verified_rounded : Icons.shield_outlined,
                size: 16,
              ),
              label: Text(call.verified ? 'Verified' : 'Unverified'),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 16, left: 4),
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(44, 40),
                padding: const EdgeInsets.symmetric(horizontal: 15),
              ),
              onPressed: widget.onCall,
              icon: const Icon(Icons.phone_in_talk_outlined, size: 18),
              label: const Text('Call'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -.62),
              radius: .91,
              colors: [Color(dark ? 0xff182f4b : 0xffd8eaff), colors.surface],
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                child: Column(
                  children: [
                    if (call != null && !call.verified) _Retry(call),
                    if (pc.pending.isNotEmpty) ConfirmAction(pc),
                    if (pc.lines.isNotEmpty)
                      Expanded(child: Conversation(pc))
                    else
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            child: _Starters(insert: insert),
                          ),
                        ),
                      ),
                    if (pc.replying)
                      TextButton.icon(
                        onPressed: pc.interrupt,
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text("Interrupt Nex"),
                      ),
                    if (files.isNotEmpty)
                      SizedBox(
                        height: 52,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: files.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, i) => InputChip(
                            avatar: const Icon(
                              Icons.insert_drive_file_outlined,
                              size: 18,
                            ),
                            label: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 160),
                              child: Text(
                                files[i].name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            onDeleted: () => setState(() => files.removeAt(i)),
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: dark
                              ? const [Color(0xee192739), Color(0xde0c101a)]
                              : const [Colors.white, Color(0xdde7f2ff)],
                        ),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: colors.primary.withValues(alpha: .35),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: colors.primary.withValues(alpha: .08),
                            blurRadius: 25,
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          TextField(
                            controller: draft,
                            readOnly: pc.sending,
                            focusNode: focus,
                            minLines: 1,
                            maxLines: MediaQuery.sizeOf(context).height < 500
                                ? 1
                                : 3,
                            decoration: const InputDecoration(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 14,
                              ),
                              border: InputBorder.none,
                              hintText: 'Message Nex…',
                            ),
                          ),
                          Row(
                            children: [
                              IconButton.filledTonal(
                                tooltip: 'Attach files',
                                onPressed: pc.sending ? null : attach,
                                icon: const Icon(Icons.add_rounded),
                              ),
                              const Spacer(),
                              ValueListenableBuilder(
                                valueListenable: draft,
                                builder: (_, value, _) => TextButton.icon(
                                  icon: const Icon(
                                    Icons.bookmark_border_rounded,
                                    size: 18,
                                  ),
                                  onPressed:
                                      pc.sending ||
                                          (value.text.trim().isEmpty &&
                                              files.isEmpty)
                                      ? null
                                      : () {
                                          swapDraft();
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Draft saved in the sidebar for this session.',
                                              ),
                                            ),
                                          );
                                        },
                                  label: const Text('Save draft'),
                                ),
                              ),
                              IconButton.filled(
                                tooltip: pc.ready ? 'Send' : 'Connect PC',
                                onPressed: pc.sending
                                    ? null
                                    : pc.ready
                                    ? send
                                    : () => pairPc(context, pc),
                                icon: Icon(
                                  pc.ready
                                      ? Icons.arrow_upward_rounded
                                      : Icons.link,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      pc.sending
                          ? 'Uploading…'
                          : pc.paired
                          ? pc.status
                          : 'Offline  ·  Tap the link button to connect your PC',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry(this.call);
  final Call call;
  @override
  Widget build(BuildContext context) {
    final listening =
        call.phase == Phase.preparing || call.phase == Phase.listening;
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        TextButton(
          onPressed: call.check,
          child: Text(
            Theme.of(context).platform == TargetPlatform.iOS
                ? 'Retry Face ID or Touch ID'
                : 'Retry biometrics',
          ),
        ),
        if (call.enrolled)
          TextButton(
            onPressed: listening ? call.cancel : call.listen,
            child: Text(listening ? 'Stop listening' : 'Check my voice'),
          ),
        if (call.message case final message?) Text(message),
      ],
    );
  }
}

class _Starters extends StatelessWidget {
  const _Starters({required this.insert});
  final ValueChanged<String> insert;
  static const items = [
    (
      Icons.lightbulb_outline_rounded,
      'Brainstorm',
      'Help me brainstorm ideas for ',
      0xff9fc5f1,
    ),
    (
      Icons.edit_note_rounded,
      'Write a draft',
      'Help me write a draft about ',
      0xff92d9fa,
    ),
    (
      Icons.calendar_month_outlined,
      'Plan my day',
      'Plan my day around these tasks: ',
      0xffc1dcff,
    ),
    (
      Icons.subject_rounded,
      'Summarize',
      'Summarize the key points of ',
      0xff82b4f1,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        NexMark(size: (MediaQuery.sizeOf(context).height * .18).clamp(90, 164)),
        const SizedBox(height: 8),
        Text(
          'What’s on your mind?',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -1.2,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Start with a suggestion or write your own.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 30),
        LayoutBuilder(
          builder: (_, box) {
            final wide = box.maxWidth >= 600;
            final columns = wide
                ? 4
                : box.maxWidth < 270
                ? 1
                : 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (icon, label, prompt, tint) in items)
                  SizedBox(
                    width: (box.maxWidth - 12 * (columns - 1)) / columns,
                    child: Material(
                      color: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(
                          color: Color(tint).withValues(alpha: .23),
                        ),
                      ),
                      child: Ink(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(tint).withValues(
                                alpha: theme.brightness == Brightness.dark
                                    ? .16
                                    : .24,
                              ),
                              colors.surface.withValues(alpha: .35),
                            ],
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => insert(prompt),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Icon(
                                      icon,
                                      color: theme.brightness == Brightness.dark
                                          ? Color(tint)
                                          : Color.lerp(
                                              Color(tint),
                                              Colors.black,
                                              .48,
                                            ),
                                    ),
                                    Icon(
                                      Icons.north_east_rounded,
                                      size: 16,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Text(label, style: theme.textTheme.titleSmall),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
      ],
    );
  }
}
