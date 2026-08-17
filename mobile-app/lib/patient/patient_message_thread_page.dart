import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_file/open_file.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'dart:io';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/models/patient_nutritionist_message.dart';
import 'package:glucosewise_new/config/api.dart';

class PatientMessageThreadPage extends StatefulWidget {
  final int patientId;
  final int nutritionistId;
  final String nutritionistName;
  final String? nutritionistProfileImage;

  const PatientMessageThreadPage({
    super.key,
    required this.patientId,
    required this.nutritionistId,
    required this.nutritionistName,
    this.nutritionistProfileImage,
  });

  @override
  State<PatientMessageThreadPage> createState() =>
      _PatientMessageThreadPageState();
}

class _PatientMessageThreadPageState extends State<PatientMessageThreadPage> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  bool _showEmojiPicker = false;
  final ImagePicker _imagePicker = ImagePicker();

  bool _isLoading = true;
  bool _isSending = false;
  String? _error;
  List<PatientNutritionistMessage> _messages = [];

  // Real-time polling
  Timer? _pollingTimer;
  bool _isPolling = false;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _startPolling();
    // WhatsApp-style: Mark conversation notifications as read when opening chat
    _markConversationNotificationsAsRead();
  }

  /// Mark all notifications for this conversation as read
  Future<void> _markConversationNotificationsAsRead() async {
    try {
      await ApiService.markConversationNotificationsAsRead(
        userId: widget.patientId,
        role: 'patient',
        conversationPartnerId: widget.nutritionistId,
      );
    } catch (e) {
      debugPrint('Failed to mark conversation notifications as read: $e');
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Start polling for new messages every 3 seconds
  void _startPolling() {
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!_isPolling && mounted) {
        _loadMessages(silent: true);
      }
    });
  }

  Future<void> _loadMessages({bool silent = false}) async {
    if (_isPolling) return;

    _isPolling = true;

    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final data = await ApiService.getPatientConversationMessages(
        patientId: widget.patientId,
        nutritionistId: widget.nutritionistId,
      );
      final msgs = data
          .map(
            (m) => PatientNutritionistMessage.fromJson(
              Map<String, dynamic>.from(m),
            ),
          )
          .toList();

      if (mounted) {
        setState(() {
          _messages = msgs;
          if (!silent) _isLoading = false;
        });

        if (!silent) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.jumpTo(
                _scrollController.position.maxScrollExtent,
              );
            }
          });
        }
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    } finally {
      _isPolling = false;
    }
  }

  /// Show message options (edit/delete) on long press
  void _showMessageOptions(
    BuildContext context,
    PatientNutritionistMessage message,
  ) {
    showCupertinoModalPopup(
      context: context,
      builder: (BuildContext context) => CupertinoActionSheet(
        title: const Text('Message Options'),
        actions: [
          if (message.attachmentType == null || message.attachmentType!.isEmpty)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(context);
                _editMessage(message);
              },
              child: const Text('Edit Message'),
            ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(context);
              _deleteMessage(message);
            },
            child: const Text('Delete Message'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  /// Show edit message dialog
  void _editMessage(PatientNutritionistMessage message) {
    final controller = TextEditingController(text: message.messageText);

    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Edit Message'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: controller,
            maxLines: 3,
            placeholder: 'Message',
            autofocus: true,
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('Save'),
            onPressed: () async {
              Navigator.pop(context);
              await _performEdit(message.id, controller.text);
              controller.dispose();
            },
          ),
        ],
      ),
    );
  }

  /// Perform edit message API call
  Future<void> _performEdit(int messageId, String newText) async {
    if (newText.trim().isEmpty) return;

    try {
      await ApiService.editPatientMessage(
        patientId: widget.patientId,
        messageId: messageId,
        newMessage: newText.trim(),
      );

      await _loadMessages(silent: true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Message edited'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to edit: $e')));
      }
    }
  }

  /// Show delete confirmation dialog
  void _deleteMessage(PatientNutritionistMessage message) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Delete Message'),
        content: const Text('Are you sure you want to delete this message?'),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Delete'),
            onPressed: () async {
              Navigator.pop(context);
              await _performDelete(message.id);
            },
          ),
        ],
      ),
    );
  }

  /// Perform delete message API call
  Future<void> _performDelete(int messageId) async {
    try {
      await ApiService.deletePatientMessage(
        patientId: widget.patientId,
        messageId: messageId,
      );

      await _loadMessages(silent: true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Message deleted'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
      }
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() {
      _isSending = true;
    });

    try {
      final sent = await ApiService.sendPatientMessage(
        patientId: widget.patientId,
        nutritionistId: widget.nutritionistId,
        message: text,
      );

      final msg = PatientNutritionistMessage.fromJson(
        Map<String, dynamic>.from(sent),
      );

      setState(() {
        _messages.add(msg);
        _messageController.clear();
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to send message: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  void _toggleEmojiPicker() {
    setState(() {
      _showEmojiPicker = !_showEmojiPicker;
      if (_showEmojiPicker) {
        _focusNode.unfocus();
      }
    });
  }

  void _onEmojiSelected(Emoji emoji) {
    final text = _messageController.text;
    final selection = _messageController.selection;

    final start = selection.start >= 0 ? selection.start : text.length;
    final end = selection.end >= start ? selection.end : start;

    final safeStart = start.clamp(0, text.length);
    final safeEnd = end.clamp(safeStart, text.length);

    final newText = text.replaceRange(safeStart, safeEnd, emoji.emoji);
    _messageController.text = newText;

    final newCursorPosition = safeStart + emoji.emoji.length;
    _messageController.selection = TextSelection.fromPosition(
      TextPosition(
        offset: newCursorPosition.clamp(0, _messageController.text.length),
      ),
    );
  }

  void _onBackspacePressed() {
    final text = _messageController.text;
    final selection = _messageController.selection;

    final start = selection.start >= 0 ? selection.start : text.length;
    final end = selection.end >= start ? selection.end : start;

    if (start > 0 && start <= text.length) {
      final safeStart = (start - 1).clamp(0, text.length);
      final safeEnd = end.clamp(safeStart, text.length);

      final newText = text.replaceRange(safeStart, safeEnd, '');
      _messageController.text = newText;

      final newCursorPosition = safeStart.clamp(
        0,
        _messageController.text.length,
      );
      _messageController.selection = TextSelection.fromPosition(
        TextPosition(offset: newCursorPosition),
      );
    }
  }

  Future<void> _showAttachmentOptions() async {
    showCupertinoModalPopup(
      context: context,
      builder: (BuildContext context) => CupertinoActionSheet(
        title: const Text('Send Attachment'),
        actions: <CupertinoActionSheetAction>[
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(context);
              _pickImage(ImageSource.camera);
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.camera, size: 20),
                SizedBox(width: 8),
                Text('Take Photo'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(context);
              _pickImage(ImageSource.gallery);
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.photo, size: 20),
                SizedBox(width: 8),
                Text('Choose Photo'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(context);
              _pickFile();
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.doc, size: 20),
                SizedBox(width: 8),
                Text('Choose Document'),
              ],
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _imagePicker.pickImage(source: source);
      if (image != null) {
        final file = File(image.path);
        final meta = await ApiService.uploadPatientMessageAttachment(
          patientId: widget.patientId,
          file: file,
        );

        final fullUrl = meta['attachment_url'] != null
            ? '${ApiConfig.baseUrl}${meta['attachment_url']}'
            : null;

        await _sendMessageWithAttachment(
          attachment: meta,
          isImage: true,
          localPath: image.path,
          remoteUrl: fullUrl,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error picking image: $e')));
      }
    }
  }

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final pf = result.files.first;
        if (pf.path == null) {
          throw Exception('File path is null');
        }
        final file = File(pf.path!);
        final meta = await ApiService.uploadPatientMessageAttachment(
          patientId: widget.patientId,
          file: file,
        );

        final fullUrl = meta['attachment_url'] != null
            ? '${ApiConfig.baseUrl}${meta['attachment_url']}'
            : null;

        await _sendMessageWithAttachment(
          attachment: meta,
          isImage: false,
          localPath: pf.path,
          remoteUrl: fullUrl,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error picking file: $e')));
      }
    }
  }

  Future<void> _sendMessageWithAttachment({
    required Map<String, dynamic> attachment,
    required bool isImage,
    String? localPath,
    String? remoteUrl,
  }) async {
    try {
      final sent = await ApiService.sendPatientMessage(
        patientId: widget.patientId,
        nutritionistId: widget.nutritionistId,
        message: '',
        attachmentType: attachment['attachment_type'] as String?,
        attachmentUrl: attachment['attachment_url'] as String?,
        attachmentName: attachment['attachment_name'] as String?,
        attachmentSize: attachment['attachment_size'] as int?,
        attachmentMime: attachment['attachment_mime'] as String?,
        attachmentPages: attachment['attachment_pages'] as int?,
      );

      final msg = PatientNutritionistMessage.fromJson(
        Map<String, dynamic>.from(sent),
      );

      setState(() {
        _messages.add(msg);
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to send message: $e')));
      }
    }
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      body: Column(
        children: [
          // Header
          Container(
            decoration: BoxDecoration(
              color: CupertinoColors.systemBackground.resolveFrom(context),
              border: Border(
                bottom: BorderSide(
                  color: CupertinoColors.separator.resolveFrom(context),
                  width: 0.5,
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    () {
                      ImageProvider? avatarImage;
                      final path = widget.nutritionistProfileImage;
                      if (path != null && path.isNotEmpty) {
                        if (path.startsWith('http')) {
                          avatarImage = NetworkImage(path);
                        } else if (path.startsWith('assets/')) {
                          avatarImage = AssetImage(path);
                        } else {
                          avatarImage = NetworkImage(
                            '${ApiConfig.baseUrl}/uploads/profile_images/$path',
                          );
                        }
                      }

                      if (avatarImage != null) {
                        return Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: CircleAvatar(
                            radius: 22,
                            backgroundColor: const Color(0xFFE8F5E9),
                            backgroundImage: avatarImage,
                          ),
                        );
                      }

                      return Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: const Color(0xFFE8F5E9),
                          child: Text(
                            widget.nutritionistName.isNotEmpty
                                ? widget.nutritionistName[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                              color: Color(0xFF2E7D32),
                              fontWeight: FontWeight.w600,
                              fontSize: 18,
                              fontFamily: '.SF Pro Display',
                            ),
                          ),
                        ),
                      );
                    }(),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.nutritionistName,
                            style: const TextStyle(
                              fontFamily: '.SF Pro Display',
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1C1C1E),
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Nutritionist',
                            style: TextStyle(
                              fontFamily: '.SF Pro Text',
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: CupertinoColors.systemGrey.resolveFrom(
                                context,
                              ),
                              letterSpacing: -0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Messages
          Expanded(
            child: _isLoading
                ? const Center(child: CupertinoActivityIndicator())
                : _error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Failed to load messages',
                          style: TextStyle(
                            color: Color(0xFF8A8F98),
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          onPressed: _loadMessages,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final m = _messages[index];
                      final isFromContact = m.isFromNutritionist;
                      // Determine message type based on attachment
                      final hasAttachment =
                          (m.attachmentType ?? '').isNotEmpty &&
                          (m.attachmentUrl ?? '').isNotEmpty;
                      final isImage = m.attachmentType == 'image';

                      Widget messageWidget;
                      if (hasAttachment) {
                        messageWidget = _AttachmentBubble(
                          message: m,
                          isFromContact: isFromContact,
                          time: _formatTime(m.createdAt),
                          isImage: isImage,
                          isEdited: false, // Attachments can't be edited
                        );
                      } else {
                        messageWidget = _MessageBubble(
                          text: m.messageText,
                          isFromContact: isFromContact,
                          time: _formatTime(m.createdAt),
                          isEdited: false, // TODO: Get from message model
                        );
                      }

                      // Add long-press for own messages
                      if (!isFromContact) {
                        return GestureDetector(
                          onLongPress: () => _showMessageOptions(context, m),
                          child: messageWidget,
                        );
                      }

                      return messageWidget;
                    },
                  ),
          ),
          // Input bar
          Container(
            decoration: BoxDecoration(
              color: CupertinoColors.systemBackground.resolveFrom(context),
              border: Border(
                top: BorderSide(
                  color: CupertinoColors.separator.resolveFrom(context),
                  width: 0.5,
                ),
              ),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).padding.bottom + 8,
              top: 10,
              left: 12,
              right: 12,
            ),
            child: SafeArea(
              top: false,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Plus icon (attach)
                  GestureDetector(
                    onTap: _showAttachmentOptions,
                    child: Container(
                      width: 34,
                      height: 34,
                      margin: const EdgeInsets.only(bottom: 4),
                      decoration: const BoxDecoration(
                        color: Color(0xFF007AFF),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        CupertinoIcons.add,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 120),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: const Color(0xFFE5E5EA),
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              focusNode: _focusNode,
                              style: const TextStyle(
                                fontFamily: '.SF Pro Text',
                                fontSize: 17,
                                color: Color(0xFF1C1C1E),
                                height: 1.3,
                              ),
                              maxLines: null,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                hintText: 'Message',
                                hintStyle: TextStyle(
                                  fontFamily: '.SF Pro Text',
                                  color: Color(0xFF8E8E93),
                                  fontSize: 17,
                                ),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                              ),
                              onTap: () {
                                if (_showEmojiPicker) {
                                  setState(() => _showEmojiPicker = false);
                                }
                              },
                            ),
                          ),
                          // Emoji button
                          GestureDetector(
                            onTap: _toggleEmojiPicker,
                            child: Container(
                              padding: const EdgeInsets.only(
                                right: 10,
                                bottom: 6,
                                left: 4,
                              ),
                              child: Icon(
                                CupertinoIcons.smiley,
                                color: _showEmojiPicker
                                    ? const Color(0xFF007AFF)
                                    : const Color(0xFF8E8E93),
                                size: 24,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Send button
                  GestureDetector(
                    onTap: _isSending ? null : _sendMessage,
                    child: Container(
                      width: 34,
                      height: 34,
                      margin: const EdgeInsets.only(bottom: 4),
                      decoration: BoxDecoration(
                        color: _messageController.text.trim().isEmpty
                            ? const Color(0xFFE5E5EA)
                            : const Color(0xFF007AFF),
                        shape: BoxShape.circle,
                      ),
                      child: _isSending
                          ? const Padding(
                              padding: EdgeInsets.all(8.0),
                              child: CupertinoActivityIndicator(
                                color: Colors.white,
                                radius: 8,
                              ),
                            )
                          : Icon(
                              CupertinoIcons.arrow_up,
                              color: _messageController.text.trim().isEmpty
                                  ? const Color(0xFF8E8E93)
                                  : Colors.white,
                              size: 20,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_showEmojiPicker)
            SizedBox(
              height: 250,
              child: Builder(
                builder: (context) {
                  try {
                    return EmojiPicker(
                      onEmojiSelected: (category, emoji) {
                        _onEmojiSelected(emoji);
                      },
                      onBackspacePressed: _onBackspacePressed,
                      config: const Config(
                        height: 250,
                        checkPlatformCompatibility: false,
                      ),
                    );
                  } catch (e) {
                    return Container(
                      height: 250,
                      color: const Color(0xFFF2F2F7),
                      child: const Center(
                        child: Text(
                          'Emoji picker unavailable',
                          style: TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 16,
                          ),
                        ),
                      ),
                    );
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final String text;
  final bool isFromContact;
  final String time;
  final bool isEdited;

  const _MessageBubble({
    required this.text,
    required this.isFromContact,
    required this.time,
    this.isEdited = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isFromContact) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 4, right: 60),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                    bottomRight: Radius.circular(20),
                    bottomLeft: Radius.circular(4),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  text,
                  style: const TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 16,
                    color: Color(0xFF1C1C1E),
                    height: 1.35,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    time,
                    style: const TextStyle(
                      fontFamily: '.SF Pro Text',
                      fontSize: 11,
                      color: Color(0xFF8E8E93),
                      letterSpacing: -0.1,
                    ),
                  ),
                  if (isEdited) ...[
                    const SizedBox(width: 4),
                    const Text(
                      '• Edited',
                      style: TextStyle(
                        fontFamily: '.SF Pro Text',
                        fontSize: 11,
                        color: Color(0xFF8E8E93),
                        fontStyle: FontStyle.italic,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 60, right: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (isEdited) ...[
              const Padding(
                padding: EdgeInsets.only(bottom: 2, right: 6),
                child: Text(
                  'Edited',
                  style: TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 11,
                    color: Color(0xFF8E8E93),
                    fontStyle: FontStyle.italic,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                time,
                style: const TextStyle(
                  fontFamily: '.SF Pro Text',
                  fontSize: 11,
                  color: Color(0xFF8E8E93),
                  letterSpacing: -0.1,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF007AFF), Color(0xFF0051D5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                    bottomLeft: Radius.circular(20),
                    bottomRight: Radius.circular(4),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF007AFF).withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  text,
                  style: const TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 16,
                    color: Colors.white,
                    height: 1.35,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
  }
}

class _AttachmentBubble extends StatelessWidget {
  final PatientNutritionistMessage message;
  final bool isFromContact;
  final String time;
  final bool isImage;
  final bool isEdited;

  const _AttachmentBubble({
    required this.message,
    required this.isFromContact,
    required this.time,
    required this.isImage,
    this.isEdited = false,
  });

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _openFile(BuildContext context, String? fileUrl) async {
    if (fileUrl == null || fileUrl.isEmpty) return;

    try {
      if (fileUrl.startsWith('http')) {
        // Remote file from backend: open in browser / external app
        final ok = await launchUrlString(fileUrl);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open file URL')),
          );
        }
        return;
      }

      final result = await OpenFile.open(fileUrl);
      if (context.mounted && result.type != ResultType.done) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message.isNotEmpty
                  ? result.message
                  : 'Unable to open file',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error opening file: $e')));
      }
    }
  }

  void _showFullScreenImage(BuildContext context, String imagePath) {
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (context) => _FullScreenImagePage(imagePath: imagePath),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final attachmentUrl = message.attachmentUrl;
    final attachmentName = message.attachmentName ?? 'Attachment';
    final maxWidth = MediaQuery.of(context).size.width * 0.7;

    // Image attachment
    if (isImage && attachmentUrl != null && attachmentUrl.isNotEmpty) {
      final url = attachmentUrl.startsWith('http')
          ? attachmentUrl
          : '${ApiConfig.baseUrl}$attachmentUrl';

      final imageBubble = GestureDetector(
        onTap: () => _showFullScreenImage(context, url),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17.5),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 300),
            child: Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: maxWidth,
                  height: 200,
                  color: Colors.grey[300],
                  child: const Icon(
                    CupertinoIcons.photo,
                    size: 48,
                    color: Colors.grey,
                  ),
                );
              },
            ),
          ),
        ),
      );

      if (isFromContact) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const SizedBox(width: 12),
              Flexible(child: imageBubble),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  time,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8E8E93),
                  ),
                ),
              ),
            ],
          ),
        );
      }else {
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                time,
                style: const TextStyle(fontSize: 12, color: Color(0xFF8E8E93)),
              ),
              const SizedBox(width: 8),
              Flexible(child: imageBubble),
            ],
          ),
        );
      }
    }

    // File attachment
    final fileUrl = attachmentUrl != null && attachmentUrl.isNotEmpty
        ? (attachmentUrl.startsWith('http')
              ? attachmentUrl
              : '${ApiConfig.baseUrl}$attachmentUrl')
        : null;

    final fileBubble = GestureDetector(
      onTap: () => _openFile(context, fileUrl),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isFromContact ? Colors.white : const Color(0xFF007AFF),
          borderRadius: BorderRadius.circular(17.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isFromContact
                    ? const Color(0xFF007AFF).withValues(alpha: 0.1)
                    : Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                CupertinoIcons.doc,
                color: isFromContact ? const Color(0xFF007AFF) : Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth - 80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attachmentName,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isFromContact
                          ? const Color(0xFF1C1C1E)
                          : Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (message.attachmentSize != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _formatFileSize(message.attachmentSize!),
                      style: TextStyle(
                        fontSize: 13,
                        color: isFromContact
                            ? const Color(0xFF8E8E93)
                            : Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (isFromContact) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 36),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                fileBubble,
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    time,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8E8E93),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    } else {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              time,
              style: const TextStyle(fontSize: 12, color: Color(0xFF8E8E93)),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: fileBubble,
              ),
            ),
          ],
        ),
      );
    }
  }
}

class _FullScreenImagePage extends StatelessWidget {
  final String imagePath;

  const _FullScreenImagePage({required this.imagePath});

  @override
  Widget build(BuildContext context) {
    final imageWidget = imagePath.startsWith('http')
        ? Image.network(
            imagePath,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return const Center(
                child: Icon(
                  CupertinoIcons.exclamationmark_triangle,
                  color: Colors.white,
                  size: 48,
                ),
              );
            },
          )
        : Image.file(
            File(imagePath),
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return const Center(
                child: Icon(
                  CupertinoIcons.exclamationmark_triangle,
                  color: Colors.white,
                  size: 48,
                ),
              );
            },
          );

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: imageWidget,
              ),
            ),
            Positioned(
              top: 16,
              left: 16,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    CupertinoIcons.xmark,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
