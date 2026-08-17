import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../widgets/ios_back_button.dart';
import 'nutritionist_chat_detail.dart';
import 'nutritionist_compose_message_page.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';

class NutritionistMessages extends StatefulWidget {
  final int nutritionistId;

  const NutritionistMessages({super.key, required this.nutritionistId});

  @override
  State<NutritionistMessages> createState() => _NutritionistMessagesState();
}

class _NutritionistMessagesState extends State<NutritionistMessages> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Loaded from API
  List<ChatConversation> _conversations = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final raw = await ApiService.getNutritionistMessageContacts(
        widget.nutritionistId,
      );
      final list = raw.map((m) {
        final name = (m['patient_name'] ?? 'Patient') as String;
        final profileImage = m['profile_image'] as String?;
        final lastMessage = (m['last_message'] ?? '') as String? ?? '';
        final lastMessageType = (m['last_message_type'] ?? '')
            .toString(); // text/image/file
        final lastAttachmentPages = m['last_attachment_pages'] as int?;
        final unreadCount = int.tryParse('${m['unread_count'] ?? 0}') ?? 0;
        final lastAt = (m['last_message_at'] ?? '').toString();

        // Simple timestamp formatting for now
        final timestamp = lastAt.isEmpty
            ? ''
            : lastAt.substring(0, 16); // YYYY-MM-DD HH:MM

        return ChatConversation(
          patientId: m['patient_id'] as int,
          clientName: name,
          lastMessage: lastMessage,
          lastMessageType: lastMessageType,
          lastAttachmentPages: lastAttachmentPages,
          timestamp: timestamp,
          unreadCount: unreadCount,
          hasProfileImage: profileImage != null && profileImage.isNotEmpty,
          profileImagePath: profileImage,
          isSelected: false,
          isUnread: unreadCount > 0,
        );
      }).toList();

      setState(() {
        _conversations = list;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshData() async {
    await _loadConversations();
  }

  List<ChatConversation> get _filteredConversations {
    if (_searchQuery.isEmpty) {
      return _conversations;
    }
    return _conversations
        .where(
          (conv) => conv.clientName.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          ),
        )
        .toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _handleCompose() {
    // Navigate to compose message page (select patient)
    Navigator.push(
      context,
      SwipeablePageRoute.create(
        builder: (context) => NutritionistComposeMessagePage(
          nutritionistId: widget.nutritionistId,
        ),
      ),
    ).then((_) {
      // Refresh conversations when returning
      _loadConversations();
    });
  }

  void _handleChatTap(ChatConversation conversation) {
    Navigator.push(
      context,
      SwipeablePageRoute.create(
        builder: (context) => NutritionistChatDetail(
          nutritionistId: widget.nutritionistId,
          patientId: conversation.patientId,
          contactName: conversation.clientName,
          contactImagePath: conversation.profileImagePath,
        ),
      ),
    ).then((_) => _loadConversations());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Messages',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
            decoration: TextDecoration.none,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _handleCompose,
            icon: const Icon(
              CupertinoIcons.square_pencil,
              color: Color(0xFF1C1C1E),
              size: 24,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search Bar (iOS style)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value;
                    });
                  },
                  style: const TextStyle(
                    fontSize: 17,
                    color: Color(0xFF1C1C1E),
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Search',
                    hintStyle: TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 16,
                    ),
                    border: InputBorder.none,
                    prefixIcon: Icon(
                      CupertinoIcons.search,
                      color: Color(0xFF8E8E93),
                      size: 18,
                    ),
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),

            // Chat List
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshData,
                child: _isLoading
                    ? ListView(children: [const SizedBox(height: 200), const Center(child: CupertinoActivityIndicator())])
                    : _error != null
                    ? ListView(
                        children: [
                          const SizedBox(height: 200),
                          Column(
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
                                onPressed: _loadConversations,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ],
                      )
                    : _filteredConversations.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 200),
                          Center(
                            child: Text(
                              _searchQuery.isEmpty
                                  ? 'No messages yet'
                                  : 'No clients found',
                              style: const TextStyle(
                                color: Color(0xFF8A8F98),
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: _filteredConversations.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        thickness: 0.5,
                        indent:
                            68, // 16px left + 30px avatar + 12px spacing + 10px
                        color: const Color(0xFFE5E5E5).withValues(alpha: 0.1),
                      ),
                      itemBuilder: (context, index) {
                        final conversation = _filteredConversations[index];
                        return _ChatListItem(
                          conversation: conversation,
                          onTap: () => _handleChatTap(conversation),
                        );
                      },
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChatConversation {
  final int patientId;
  final String clientName;
  final String lastMessage;
  final String? lastMessageType; // 'text', 'image', 'file' or null
  final int? lastAttachmentPages;
  final String timestamp;
  final int unreadCount;
  final bool hasProfileImage;
  final String? profileImagePath;
  final String? initials;
  final bool isSelected;
  final bool isUnread;

  ChatConversation({
    required this.patientId,
    required this.clientName,
    required this.lastMessage,
    this.lastMessageType,
    this.lastAttachmentPages,
    required this.timestamp,
    required this.unreadCount,
    required this.hasProfileImage,
    this.profileImagePath,
    this.initials,
    required this.isSelected,
    required this.isUnread,
  });
}

class _ChatListItem extends StatelessWidget {
  final ChatConversation conversation;
  final VoidCallback onTap;

  const _ChatListItem({required this.conversation, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        color: Colors.transparent,
        padding: const EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: 12,
        ),
        child: Row(
          children: [
            // Profile Picture / Avatar
            () {
              ImageProvider? avatarImage;
              final path = conversation.profileImagePath;
              if (conversation.hasProfileImage &&
                  path != null &&
                  path.isNotEmpty) {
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
                return CircleAvatar(
                  radius: 30,
                  backgroundImage: avatarImage,
                  backgroundColor: const Color(0xFFF2F2F7),
                );
              }

              return CircleAvatar(
                radius: 30,
                backgroundColor: const Color(0xFF007AFF),
                child: Text(
                  (conversation.initials ?? conversation.clientName[0])
                      .toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 18,
                  ),
                ),
              );
            }(),
            const SizedBox(
              width: 12,
            ), // Space between avatar and text (iOS standard)
            // Client Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          conversation.clientName,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1C1C1E),
                                letterSpacing: -0.4,
                                decoration: TextDecoration.none,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        conversation.timestamp,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 15,
                          color: const Color(0xFF8E8E93).withValues(alpha: 0.7),
                          fontWeight: FontWeight.w400,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (conversation.lastMessageType == 'file') ...[
                    Row(
                      children: [
                        const Icon(
                          CupertinoIcons.doc_fill,
                          size: 15,
                          color: Color(0xFF8E8E93),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            conversation.lastMessage,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  fontSize: 15,
                                  color: conversation.isUnread
                                      ? const Color(
                                          0xFF1C1C1E,
                                        ).withValues(alpha: 0.62)
                                      : const Color(
                                          0xFF8E8E93,
                                        ).withValues(alpha: 0.65),
                                  fontWeight: FontWeight.w400,
                                  decoration: TextDecoration.none,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    if (conversation.lastAttachmentPages != null)
                      Text(
                        '${conversation.lastAttachmentPages} ${conversation.lastAttachmentPages == 1 ? 'page' : 'pages'}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          color: const Color(0xFF8E8E93).withValues(alpha: 0.7),
                          decoration: TextDecoration.none,
                        ),
                      ),
                  ] else
                    Row(
                      children: [
                        if (conversation.lastMessageType == 'image') ...[
                          const Icon(
                            CupertinoIcons.camera_fill,
                            size: 15,
                            color: Color(0xFF8E8E93),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            conversation.lastMessage,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  fontSize: 15,
                                  color: conversation.isUnread
                                      ? const Color(
                                          0xFF1C1C1E,
                                        ).withValues(alpha: 0.62)
                                      : const Color(
                                          0xFF8E8E93,
                                        ).withValues(alpha: 0.65),
                                  fontWeight: FontWeight.w400,
                                  decoration: TextDecoration.none,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),

            // Unread Badge
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (conversation.unreadCount > 0) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: conversation.unreadCount > 9 ? 6.0 : 7.0,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF007AFF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      conversation.unreadCount > 99
                          ? '99+'
                          : '${conversation.unreadCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
