import 'package:immich_mobile/domain/models/person.model.dart';

/// Result of saving a person name. [mergedInto] is set when the current person
/// was merged into an existing person with the same name.
class PersonNameEditOutcome {
  const PersonNameEditOutcome.saved(this.name) : mergedInto = null;

  PersonNameEditOutcome.merged(Person person) : name = person.name, mergedInto = person;

  final String name;
  final Person? mergedInto;
}
