import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_file/open_file.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'dart:io';

class NutritionistChatDetail extends StatefulWidget {
  final int nutritionistId;
  final int patientId;
  final String contactName;
  final String? contactImagePath;

  const NutritionistChatDetail({
    super.key,
    required this.nutritionistId,
    required this.patientId,
    required this.contactName,
    this.contactImagePath,
  });

  @override
  State<NutritionistChatDetail> createState() => _NutritionistChatDetailState();
}

class _NutritionistChatDetailState extends State<NutritionistChatDetail> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  bool _showEmojiPicker = false;
  final FocusNode _focusNode = FocusNode();

  final List<ChatMessage> _messages = [];
  bool _isLoading = true;
  String? _error;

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
        userId: widget.nutritionistId,
        role: 'nutritionist',
        conversationPartnerId: widget.patientId,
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
    if (_isPolling) return; // Prevent concurrent requests

    _isPolling = true;

    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final data = await ApiService.getNutritionistConversationMessages(
        nutritionistId: widget.nutritionistId,
        patientId: widget.patientId,
      );
      final msgs = data.map((m) {
        final senderRole = (m['sender_role'] ?? '').toString();
        final id = m['id'] as int? ?? 0;
        final createdAt = (m['created_at'] ?? '').toString();
        final isFromContact = senderRole == 'patient';

        String text = (m['message_text'] ?? '').toString();
        final attachmentType = (m['attachment_type'] ?? '').toString();
        final rawUrl = (m['attachment_url'] ?? '').toString();
        final attachmentName = m['attachment_name']?.toString();
        final attachmentSize = (m['attachment_size'] as num?)?.toInt();

        MessageType msgType = MessageType.text;
        String? imagePath;
        String? filePath;
        String? fileName;
        int? fileSize;

        if (attachmentType == 'image' && rawUrl.isNotEmpty) {
          msgType = MessageType.image;
          final url = rawUrl.startsWith('http')
              ? rawUrl
              : '${ApiConfig.baseUrl}$rawUrl';
          imagePath = url;
          if (text.isEmpty) {
            text = attachmentName ?? '';
          }
        } else if (attachmentType == 'file' && rawUrl.isNotEmpty) {
          msgType = MessageType.file;
          final url = rawUrl.startsWith('http')
              ? rawUrl
              : '${ApiConfig.baseUrl}$rawUrl';
          filePath = url;
          fileName = attachmentName;
          fileSize = attachmentSize;
          if (text.isEmpty) {
            text = attachmentName ?? '';
          }
        }

        return ChatMessage(
          id: id,
          text: text,
          isFromContact: isFromContact,
          timestamp: _formatTimeString(createdAt),
          isRead:
              (m['is_read'] == 1) ||
              (m['is_read'] == true) ||
              (m['is_read']?.toString() == '1'),
          messageType: msgType,
          imagePath: imagePath,
          filePath: filePath,
          fileName: fileName,
          fileSize: fileSize,
          isEdited: m['is_edited'] == 1 || m['is_edited'] == true,
        );
      }).toList();

      if (mounted) {
        setState(() {
          _messages
            ..clear()
            ..addAll(msgs);
          if (!silent) _isLoading = false;
        });

        // Only auto-scroll if not silent (user action)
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

  void _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    final text = _messageController.text.trim();

    setState(() {
      _messageController.clear();
      _showEmojiPicker = false;
    });

    try {
      final sent = await ApiService.sendNutritionistMessage(
        nutritionistId: widget.nutritionistId,
        patientId: widget.patientId,
        message: text,
      );

      final createdAt = (sent['created_at'] ?? '').toString();

      setState(() {
        _messages.add(
          ChatMessage(
            id: sent['id'] as int? ?? 0,
            text: (sent['message_text'] ?? text).toString(),
            isFromContact: false,
            timestamp: _formatTimeString(createdAt),
            isRead: false,
            messageType: MessageType.text,
          ),
        );
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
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

  /// Show message options (edit/delete) on long press
  void _showMessageOptions(BuildContext context, ChatMessage message) {
    showCupertinoModalPopup(
      context: context,
      builder: (BuildContext context) => CupertinoActionSheet(
        title: const Text('Message Options'),
        actions: [
          if (message.messageType == MessageType.text)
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
  void _editMessage(ChatMessage message) {
    final controller = TextEditingController(text: message.text);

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
      await ApiService.editNutritionistMessage(
        nutritionistId: widget.nutritionistId,
        messageId: messageId,
        newMessage: newText.trim(),
      );

      // Reload messages to show edit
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
  void _deleteMessage(ChatMessage message) {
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
      await ApiService.deleteNutritionistMessage(
        nutritionistId: widget.nutritionistId,
        messageId: messageId,
      );

      // Reload messages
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

  String _formatTimeString(String createdAt) {
    if (createdAt.isEmpty) return '';
    final parsed = DateTime.tryParse(createdAt);
    if (parsed == null) return createdAt;
    return _getCurrentTimeFrom(parsed);
  }

  String _getCurrentTimeFrom(DateTime dt) {
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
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

    // Validate selection indices
    final start = selection.start >= 0 ? selection.start : text.length;
    final end = selection.end >= start ? selection.end : start;

    // Ensure indices are within bounds
    final safeStart = start.clamp(0, text.length);
    final safeEnd = end.clamp(safeStart, text.length);

    final newText = text.replaceRange(safeStart, safeEnd, emoji.emoji);
    _messageController.text = newText;

    // Set cursor position after the inserted emoji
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

    // Validate selection indices
    final start = selection.start >= 0 ? selection.start : text.length;
    final end = selection.end >= start ? selection.end : start;

    if (start > 0 && start <= text.length) {
      final safeStart = (start - 1).clamp(0, text.length);
      final safeEnd = end.clamp(safeStart, text.length);

      final newText = text.replaceRange(safeStart, safeEnd, '');
      _messageController.text = newText;

      // Set cursor position after deletion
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
        final meta = await ApiService.uploadNutritionistMessageAttachment(
          nutritionistId: widget.nutritionistId,
          file: file,
        );

        final fullUrl = meta['attachment_url'] != null
            ? '${ApiConfig.baseUrl}${meta['attachment_url']}'
            : null;

        await _sendMessageWithAttachment(
          attachment: meta,
          messageType: MessageType.image,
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
        final meta = await ApiService.uploadNutritionistMessageAttachment(
          nutritionistId: widget.nutritionistId,
          file: file,
        );

        final fullUrl = meta['attachment_url'] != null
            ? '${ApiConfig.baseUrl}${meta['attachment_url']}'
            : null;

        await _sendMessageWithAttachment(
          attachment: meta,
          messageType: MessageType.file,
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
    required MessageType messageType,
    String? localPath,
    String? remoteUrl,
  }) async {
    final sent = await ApiService.sendNutritionistMessage(
      nutritionistId: widget.nutritionistId,
      patientId: widget.patientId,
      message: '',
      attachmentType: attachment['attachment_type'] as String?,
      attachmentUrl: attachment['attachment_url'] as String?,
      attachmentName: attachment['attachment_name'] as String?,
      attachmentSize: attachment['attachment_size'] as int?,
      attachmentMime: attachment['attachment_mime'] as String?,
      attachmentPages: attachment['attachment_pages'] as int?,
    );

    final createdAt = (sent['created_at'] ?? '').toString();
    final timestamp = _formatTimeString(createdAt);

    setState(() {
      _messages.add(
        ChatMessage(
          id: sent['id'] as int? ?? 0,
          text: attachment['attachment_name']?.toString() ?? '',
          isFromContact: false,
          timestamp: timestamp,
          isRead: false,
          messageType: messageType,
          imagePath: messageType == MessageType.image
              ? (localPath ?? remoteUrl)
              : null,
          filePath: messageType == MessageType.file ? remoteUrl : null,
          fileName: attachment['attachment_name']?.toString(),
          fileSize: attachment['attachment_size'] as int?,
        ),
      );
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      body: Column(
        children: [
          // Header (iOS style)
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
                    // Profile picture
                    () {
                      ImageProvider? avatarImage;
                      final path = widget.contactImagePath;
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
                            widget.contactName[0].toUpperCase(),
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
                    // Contact name
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.contactName,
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
                            'Patient',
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

          // Messages List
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
                      final message = _messages[index];
                      return GestureDetector(
                        onLongPress: () {
                          // Only allow edit/delete for own messages (not from contact)
                          if (!message.isFromContact) {
                            _showMessageOptions(context, message);
                          }
                        },
                        child: _MessageBubble(
                          message: message,
                          showProfilePicture:
                              message.isFromContact &&
                              (index == 0 ||
                                  !_messages[index - 1].isFromContact),
                        ),
                      );
                    },
                  ),
          ),

          // Message Input Bar (iOS style)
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
                              onSubmitted: (_) {
                                if (_showEmojiPicker) {
                                  setState(() => _showEmojiPicker = false);
                                }
                                _sendMessage();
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
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _messageController,
                    builder: (context, value, child) {
                      final hasText = value.text.trim().isNotEmpty;
                      return GestureDetector(
                        onTap: hasText ? _sendMessage : null,
                        child: Container(
                          width: 34,
                          height: 34,
                          margin: const EdgeInsets.only(bottom: 4),
                          decoration: BoxDecoration(
                            color: hasText
                                ? const Color(0xFF007AFF)
                                : const Color(0xFFE5E5EA),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            CupertinoIcons.arrow_up,
                            color: hasText
                                ? Colors.white
                                : const Color(0xFF8E8E93),
                            size: 20,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // Emoji Picker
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
                      config: Config(
                        height: 250,
                        checkPlatformCompatibility: false,
                        emojiViewConfig: EmojiViewConfig(
                          backgroundColor: const Color(0xFFF2F2F7),
                        ),
                      ),
                    );
                  } catch (e) {
                    // Fallback if emoji picker fails to load
                    return Container(
                      height: 250,
                      color: const Color(0xFFF2F2F7),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              CupertinoIcons.exclamationmark_triangle,
                              size: 48,
                              color: Color(0xFF8E8E93),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Emoji picker unavailable',
                              style: TextStyle(
                                color: Color(0xFF8E8E93),
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _showEmojiPicker = false;
                                });
                              },
                              child: const Text('Close'),
                            ),
                          ],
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

enum MessageType { text, image, file }

class ChatMessage {
  final int id; // Add message ID for edit/delete
  final String text;
  final bool isFromContact;
  final String timestamp;
  final bool isRead;
  final bool hasProfilePicture;
  final MessageType messageType;
  final String? imagePath;
  final String? filePath;
  final String? fileName;
  final int? fileSize;
  final bool isEdited; // Track if message was edited

  ChatMessage({
    required this.id,
    required this.text,
    required this.isFromContact,
    required this.timestamp,
    this.isRead = false,
    this.hasProfilePicture = false,
    this.messageType = MessageType.text,
    this.imagePath,
    this.filePath,
    this.fileName,
    this.fileSize,
    this.isEdited = false,
  });
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool showProfilePicture;

  const _MessageBubble({
    required this.message,
    this.showProfilePicture = false,
  });

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  void _showFullScreenImage(BuildContext context, String imagePath) {
    Navigator.of(context).push(
      SwipeablePageRoute.create(
        builder: (context) => _FullScreenImagePage(imagePath: imagePath),
      ),
    );
  }

  Future<void> _openFile(
    BuildContext context,
    String? filePath,
    String? fileName,
  ) async {
    if (filePath == null || filePath.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File path not available')),
        );
      }
      return;
    }

    try {
      // If this is a remote URL, open it via url_launcher
      if (filePath.startsWith('http')) {
        final ok = await launchUrlString(filePath);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open file URL')),
          );
        }
        return;
      }

      final file = File(filePath);
      if (!await file.exists()) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('File not found')));
        }
        return;
      }

      // Local file: use open_file which handles FileProvider on Android
      final result = await OpenFile.open(filePath);

      if (context.mounted && result.type != ResultType.done) {
        final message = result.message.isNotEmpty
            ? result.message
            : 'Unable to open file';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error opening file: $e')));
      }
    }
  }

  Widget _buildMessageContent() {
    // Safety check: ensure messageType is never null
    final msgType = message.messageType;
    switch (msgType) {
      case MessageType.image:
        if (message.imagePath != null && message.imagePath!.isNotEmpty) {
          return Builder(
            builder: (context) {
              final path = message.imagePath!;
              final imageWidget = path.startsWith('http')
                  ? Image.network(
                      path,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey[300],
                          child: const Icon(
                            CupertinoIcons.photo,
                            size: 48,
                            color: Colors.grey,
                          ),
                        );
                      },
                    )
                  : Image.file(
                      File(path),
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey[300],
                          child: const Icon(
                            CupertinoIcons.photo,
                            size: 48,
                            color: Colors.grey,
                          ),
                        );
                      },
                    );

              return GestureDetector(
                onTap: () => _showFullScreenImage(context, path),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17.5),
                  child: imageWidget,
                ),
              );
            },
          );
        }
        return const SizedBox.shrink();

      case MessageType.file:
        return Builder(
          builder: (context) => GestureDetector(
            onTap: () => _openFile(context, message.filePath, message.fileName),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: message.isFromContact
                    ? Colors.white
                    : const Color(0xFF007AFF),
                borderRadius: BorderRadius.circular(17.5),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: message.isFromContact
                          ? const Color(0xFF007AFF).withValues(alpha: 0.1)
                          : Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      CupertinoIcons.doc,
                      color: message.isFromContact
                          ? const Color(0xFF007AFF)
                          : Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message.fileName ?? 'File',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: message.isFromContact
                                ? const Color(0xFF1C1C1E)
                                : Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (message.fileSize != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            _formatFileSize(message.fileSize!),
                            style: TextStyle(
                              fontSize: 13,
                              color: message.isFromContact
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
          ),
        );

      case MessageType.text:
        if (message.text.isEmpty) return const SizedBox.shrink();
        return Text(
          message.text,
          style: TextStyle(
            fontSize: 17,
            color: message.isFromContact
                ? const Color(0xFF1C1C1E)
                : Colors.white,
            height: 1.2,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Special layout for image messages to mimic large photo bubbles
    if (message.messageType == MessageType.image &&
        message.imagePath != null &&
        message.imagePath!.isNotEmpty) {
      final maxWidth = MediaQuery.of(context).size.width * 0.7;
      final imageBubble = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 350),
        child: _buildMessageContent(),
      );

      if (message.isFromContact) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (showProfilePicture)
                const SizedBox(width: 36)
              else
                const SizedBox(width: 12),
              Flexible(child: imageBubble),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  message.timestamp,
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
                message.timestamp,
                style: const TextStyle(fontSize: 12, color: Color(0xFF8E8E93)),
              ),
              const SizedBox(width: 8),
              Flexible(child: imageBubble),
            ],
          ),
        );
      }
    }

    if (message.isFromContact) {
      // Message from contact (left side)
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Message bubble
            Flexible(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.7,
                ),
                padding:
                    (message.messageType == MessageType.image ||
                        message.messageType == MessageType.file)
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                decoration:
                    (message.messageType == MessageType.image ||
                        message.messageType == MessageType.file)
                    ? null
                    : BoxDecoration(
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
                child: _buildMessageContent(),
              ),
            ),
            const SizedBox(width: 8),
            // Timestamp with edited label
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.timestamp,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8E8E93),
                  ),
                ),
                if (message.isEdited) ...[
                  const SizedBox(width: 4),
                  const Text(
                    '• Edited',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF8E8E93),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    } else {
      // Message from current user (right side)
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            // Timestamp with edited label
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message.isEdited) ...[
                  const Text(
                    'Edited • ',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF8E8E93),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                Text(
                  message.timestamp,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8E8E93),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            // Message bubble
            Flexible(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.7,
                ),
                padding:
                    (message.messageType == MessageType.image ||
                        message.messageType == MessageType.file)
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration:
                    (message.messageType == MessageType.image ||
                        message.messageType == MessageType.file)
                    ? null
                    : BoxDecoration(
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
                            color: const Color(
                              0xFF007AFF,
                            ).withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                child: _buildMessageContent(),
              ),
            ),
            const SizedBox(width: 6),
            // Read receipt (checkmark)
            Icon(
              CupertinoIcons.check_mark,
              size: 14,
              color: const Color(0xFF007AFF),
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
            // Full screen image
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: imageWidget,
              ),
            ),
            // Close button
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
