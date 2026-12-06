/// Counts how many parts of the app use each model object, so that one still closing
/// down (a conversation, or the summary's comment) cannot unload a model from under
/// the one that follows it.
library;

final Expando<int> _users = Expando<int>('chat-model-users');

/// Registers one more user of [model].
void holdModel(Object model) => _users[model] = (_users[model] ?? 0) + 1;

/// Drops one user of [model]; true when nobody else holds it.
bool releaseModel(Object model) =>
    (_users[model] = (_users[model] ?? 1) - 1) <= 0;
