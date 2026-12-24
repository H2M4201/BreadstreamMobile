import '../i18n.dart';
import '../utils/json.dart';

class InviteLink {
  InviteLink.fromJson(Json j)
    : id = j.str('id'),
      projectId = j.str('projectId'),
      role = j.str('role'),
      createdBy = j.str('createdBy'),
      createdAt = j.str('createdAt'),
      expiresAt = j.str('expiresAt'),
      revokedAt = j.strN('revokedAt');

  final String id, projectId, role, createdBy, createdAt, expiresAt;
  final String? revokedAt;
}

class InvitePreview {
  InvitePreview.fromJson(Json j)
    : projectId = j.str('projectId'),
      projectName = j.str('projectName'),
      role = j.str('role'),
      alreadyMember = j.boolean('alreadyMember');

  final String projectId, projectName, role;
  final bool alreadyMember;
}

class PendingInvitation {
  PendingInvitation.fromJson(Json j)
    : projectId = j.str('projectId'),
      projectName = j.str('projectName'),
      role = j.str('role'),
      invitedByUserId = j.str('invitedByUserId'),
      invitedByEmail = j.str('invitedByEmail'),
      createdAt = j.str('createdAt');

  final String projectId, projectName, role, invitedByUserId, invitedByEmail, createdAt;
}

class ProjectMember {
  ProjectMember.fromJson(Json j)
    : userId = j.str('userId'),
      email = j.str('email'),
      role = j.str('role'),
      createdAt = j.str('createdAt');

  final String userId, email, role, createdAt;
}

String roleLabel(String role) => switch (role) {
  'owner' => t('Owner'),
  'admin' => t('Admin'),
  'editor' => t('Editor'),
  'viewer' => t('Viewer'),
  _ => role,
};

const roleOptions = ['viewer', 'editor', 'admin'];
