import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tiktok_flutter/data/video.dart';
import 'package:tiktok_flutter/screens/user_profile_screen.dart';
import 'package:tiktok_flutter/services/social_service.dart';
import 'package:tiktok_flutter/utils/tik_tok_icons_icons.dart';
import 'package:tiktok_flutter/widgets/circle_image_animation.dart';
import 'package:tiktok_flutter/widgets/comments_sheet.dart';

class ActionsToolbar extends StatefulWidget {
  // Full dimensions of an action
  static const double ActionWidgetSize = 60.0;

// The size of the icon showen for Social Actions
  static const double ActionIconSize = 35.0;

// The size of the share social icon
  static const double ShareActionIconSize = 25.0;

// The size of the profile image in the follow Action
  static const double ProfileImageSize = 50.0;

// The size of the plus icon under the profile image in follow action
  static const double PlusIconSize = 20.0;

  final Video video;

  const ActionsToolbar({Key? key, required this.video}) : super(key: key);

  @override
  State<ActionsToolbar> createState() => _ActionsToolbarState();
}

class _ActionsToolbarState extends State<ActionsToolbar> {
  final _social = SocialService();

  bool _isLiked = false;
  bool _isFollowing = false;
  bool _likeBusy = false;
  bool _followBusy = false;
  late int _likesCount;
  late int _commentsCount;

  bool get _isOwnVideo => widget.video.userId == _social.currentUserId;

  @override
  void initState() {
    super.initState();
    _likesCount = int.tryParse(widget.video.likes) ?? 0;
    _commentsCount = int.tryParse(widget.video.comments) ?? 0;
    _loadState();
  }

  Future<void> _loadState() async {
    final results = await Future.wait([
      _social.isLiked(widget.video.id),
      _social.isFollowing(widget.video.userId),
    ]);
    if (!mounted) return;
    setState(() {
      _isLiked = results[0];
      _isFollowing = results[1];
    });
  }

  Future<void> _toggleLike() async {
    if (_likeBusy) return;
    setState(() => _likeBusy = true);
    // Atualização otimista: a UI responde na hora, sem esperar a rede.
    final wasLiked = _isLiked;
    setState(() {
      _isLiked = !wasLiked;
      _likesCount += _isLiked ? 1 : -1;
    });
    try {
      final liked = await _social.toggleLike(widget.video.id);
      if (mounted) setState(() => _isLiked = liked);
    } catch (e) {
      // Falhou: desfaz a atualização otimista.
      if (!mounted) return;
      setState(() {
        _isLiked = wasLiked;
        _likesCount += wasLiked ? 1 : -1;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erro ao curtir: $e')));
    } finally {
      if (mounted) setState(() => _likeBusy = false);
    }
  }

  Future<void> _toggleFollow() async {
    if (_followBusy || _isOwnVideo) return;
    setState(() => _followBusy = true);
    try {
      final following = await _social.toggleFollow(widget.video.userId);
      if (mounted) setState(() => _isFollowing = following);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erro ao seguir: $e')));
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  void _openComments() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentsSheet(
        videoId: widget.video.id,
        onCountChanged: (count) {
          if (mounted) setState(() => _commentsCount = count);
        },
      ),
    );
  }

  void _share() {
    SharePlus.instance.share(
      ShareParams(
        text: '${widget.video.videoTitle}\n${widget.video.url}'.trim(),
        subject: 'Vídeo de @${widget.video.user} no TikTok Flutter',
      ),
    );
  }

  void _openAuthorProfile() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserProfileScreen(
          userId: widget.video.userId,
          username: widget.video.user,
          avatarUrl: widget.video.userPic,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 100.0,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _getFollowAction(pictureUrl: widget.video.userPic),
        _getSocialAction(
          icon: TikTokIcons.heart,
          title: _likesCount.toString(),
          color: _isLiked ? Colors.pinkAccent : Colors.grey[300],
          onTap: _toggleLike,
        ),
        _getSocialAction(
          icon: TikTokIcons.chat_bubble,
          title: _commentsCount.toString(),
          onTap: _openComments,
        ),
        _getSocialAction(
          icon: TikTokIcons.reply,
          title: 'Share',
          isShare: true,
          onTap: _share,
        ),
        CircleImageAnimation(
          child: _getMusicPlayerAction(widget.video.userPic),
        )
      ]),
    );
  }

  Widget _getSocialAction({
    required String title,
    required IconData icon,
    bool isShare = false,
    Color? color,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
          margin: EdgeInsets.only(top: 15.0),
          width: 60.0,
          height: 60.0,
          child: Column(children: [
            Icon(icon,
                size: isShare ? 25.0 : 35.0, color: color ?? Colors.grey[300]),
            Padding(
              padding: EdgeInsets.only(top: isShare ? 8.0 : 8.0),
              child: Text(title,
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                      fontSize: isShare ? 14.0 : 14.0)),
            )
          ])),
    );
  }

  Widget _getFollowAction({required String pictureUrl}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openAuthorProfile,
      child: Container(
          margin: EdgeInsets.symmetric(vertical: 10.0),
          width: 60.0,
          height: 60.0,
          child: Stack(children: [
            _getProfilePicture(pictureUrl),
            if (!_isOwnVideo) _getPlusIcon(),
          ])),
    );
  }

  Widget _getPlusIcon() {
    return Positioned(
      bottom: 0,
      left: ((ActionsToolbar.ActionWidgetSize / 2) -
          (ActionsToolbar.PlusIconSize / 2)),
      child: GestureDetector(
        onTap: _toggleFollow,
        child: Container(
            width: ActionsToolbar.PlusIconSize,
            height: ActionsToolbar.PlusIconSize,
            decoration: BoxDecoration(
                color: _isFollowing
                    ? Colors.grey[600]
                    : Color.fromARGB(255, 255, 43, 84),
                borderRadius: BorderRadius.circular(15.0)),
            child: Icon(
              _isFollowing ? Icons.check : Icons.add,
              color: Colors.white,
              size: 14.0,
            )),
      ),
    );
  }

  Widget _getProfilePicture(userPic) {
    return Positioned(
        left: (ActionsToolbar.ActionWidgetSize / 2) -
            (ActionsToolbar.ProfileImageSize / 2),
        child: Container(
            padding:
                EdgeInsets.all(1.0), // Add 1.0 point padding to create border
            height: ActionsToolbar.ProfileImageSize,
            width: ActionsToolbar.ProfileImageSize,
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius:
                    BorderRadius.circular(ActionsToolbar.ProfileImageSize / 2)),
            child: ClipRRect(
                borderRadius: BorderRadius.circular(10000.0),
                child: userPic != null && (userPic as String).isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: userPic,
                        placeholder: (context, url) =>
                            new CircularProgressIndicator(),
                        errorWidget: (context, url, error) =>
                            new Icon(Icons.person),
                      )
                    : const Icon(Icons.person))));
  }

  LinearGradient get musicGradient => LinearGradient(colors: [
        Colors.grey[800]!,
        Colors.grey[900]!,
        Colors.grey[900]!,
        Colors.grey[800]!
      ], stops: [
        0.0,
        0.4,
        0.6,
        1.0
      ], begin: Alignment.bottomLeft, end: Alignment.topRight);

  Widget _getMusicPlayerAction(userPic) {
    return Container(
        margin: EdgeInsets.only(top: 10.0),
        width: ActionsToolbar.ActionWidgetSize,
        height: ActionsToolbar.ActionWidgetSize,
        child: Column(children: [
          Container(
              padding: EdgeInsets.all(11.0),
              height: ActionsToolbar.ProfileImageSize,
              width: ActionsToolbar.ProfileImageSize,
              decoration: BoxDecoration(
                  gradient: musicGradient,
                  borderRadius: BorderRadius.circular(
                      ActionsToolbar.ProfileImageSize / 2)),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(10000.0),
                  child: userPic != null && (userPic as String).isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: userPic,
                          placeholder: (context, url) =>
                              new CircularProgressIndicator(),
                          errorWidget: (context, url, error) =>
                              new Icon(Icons.person),
                        )
                      : const Icon(Icons.person, color: Colors.white54))),
        ]));
  }
}
