import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:crop_image/crop_image.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/images/image_provider.dart';
import 'package:immich_mobile/providers/auth.provider.dart';
import 'package:immich_mobile/providers/backup/backup_server.provider.dart';
import 'package:immich_mobile/providers/infrastructure/sync.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/providers/upload_profile_image.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/utils/error_handler.dart';
import 'package:immich_mobile/utils/face_crop.dart';
import 'package:immich_mobile/utils/image_converter.dart';
import 'package:immich_mobile/utils/person_avatar.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';
import 'package:immich_ui/immich_ui.dart';

@RoutePage()
class ProfilePictureCropPage extends ConsumerStatefulWidget {
  final BaseAsset asset;
  final Person? person;

  const ProfilePictureCropPage({super.key, required this.asset, this.person});

  @override
  ConsumerState<ProfilePictureCropPage> createState() => _ProfilePictureCropPageState();
}

class _ProfilePictureCropPageState extends ConsumerState<ProfilePictureCropPage> {
  late final CropController _cropController;
  bool _isLoading = false;
  bool _didInitCropController = false;

  bool get _isPersonCrop => widget.person != null;

  @override
  void initState() {
    super.initState();
    _cropController = CropController(defaultCrop: const Rect.fromLTRB(0, 0, 1, 1));

    // Lock aspect ratio to 1:1 for circular/square crop
    // CropController depends on CropImage initializing its bitmap size.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initCrop());
    });
  }

  Future<void> _initCrop() async {
    if (!mounted || _didInitCropController) {
      return;
    }
    _didInitCropController = true;

    var crop = kDefaultCropRect;
    final person = widget.person;
    final assetId = featuredPhotoAssetId(remoteId: widget.asset.remoteId);
    if (person != null && assetId != null) {
      try {
        final face = await ref.read(Store.people).faceOnAsset(personId: person.id, assetId: assetId);
        crop = faceCropRect(face);
      } catch (_) {
        crop = kDefaultCropRect;
      }
    }

    if (!mounted) {
      return;
    }

    _cropController.crop = crop;
    _cropController.aspectRatio = 1.0;
  }

  @override
  void dispose() {
    _cropController.dispose();
    super.dispose();
  }

  Future<void> _handleDone() async {
    if (_isLoading) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      if (_isPersonCrop) {
        await _savePersonFeaturedPhoto();
      } else {
        await _saveUserProfilePicture();
      }
    } catch (e, stack) {
      if (!mounted) {
        return;
      }

      if (_isPersonCrop) {
        handleError(e, stack: stack, description: 'Failed to set featured photo');
      } else {
        ImmichToast.show(
          context: context,
          msg: context.t.errors.unable_to_set_profile_picture,
          toastType: ToastType.error,
          gravity: ToastGravity.BOTTOM,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _savePersonFeaturedPhoto() async {
    final person = widget.person;
    final assetId = featuredPhotoAssetId(remoteId: widget.asset.remoteId);
    if (person == null || assetId == null) {
      return;
    }

    await ref.read(Store.people).updateFeatureFace(person.id, assetId);
    unawaited(_syncAfterFeaturedPhoto());
    if (!mounted) {
      return;
    }

    ref.read(toastServiceProvider).success(context.t.feature_photo_updated);
    unawaited(context.maybePop());
  }

  Future<void> _syncAfterFeaturedPhoto() async {
    try {
      await ref.read(syncStreamServiceProvider).sync();
    } catch (_) {
      // The featured photo is already saved; a later sync will refresh people.
    }
  }

  Future<void> _saveUserProfilePicture() async {
    final croppedImage = await _cropController.croppedImage();
    final pngBytes = await imageToUint8List(croppedImage);
    final xFile = XFile.fromData(pngBytes, mimeType: 'image/png');
    if (!context.mounted) {
      return;
    }

    final success = await ref
        .read(uploadProfileImageProvider.notifier)
        .upload(xFile, fileName: 'profile-picture.png');

    if (!mounted) {
      return;
    }

    if (success) {
      final profileImagePath = ref.read(uploadProfileImageProvider).profileImagePath;
      ref.read(authProvider.notifier).updateUserProfileImagePath(profileImagePath);
      final user = ref.read(currentUserProvider);
      if (user != null) {
        unawaited(ref.read(currentUserProvider.notifier).refresh());
      }
      unawaited(ref.read(backupServerProvider.notifier).updateDiskInfo());

      ImmichToast.show(
        context: context,
        msg: context.t.profile_picture_set,
        gravity: ToastGravity.BOTTOM,
        toastType: ToastType.success,
      );

      unawaited(context.maybePop());
    } else {
      ImmichToast.show(
        context: context,
        msg: context.t.errors.unable_to_set_profile_picture,
        toastType: ToastType.error,
        gravity: ToastGravity.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Create Image widget from asset
    final image = Image(image: getFullImageProvider(widget.asset));
    final title = _isPersonCrop ? context.t.set_as_featured_photo : context.t.set_as_my_profile_picture;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.scaffoldBackgroundColor,
        title: Text(title),
        leading: _isLoading ? null : const ImmichCloseButton(),
        actions: [
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            TextButton(onPressed: _handleDone, child: Text(context.t.ok)),
        ],
      ),
      backgroundColor: context.scaffoldBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: context.height * 0.7, maxWidth: context.width * 0.9),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(Radius.circular(7)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        spreadRadius: 2,
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    child: CropImage(controller: _cropController, image: image, gridColor: Colors.white),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
