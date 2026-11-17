import 'package:nutri_flow/core/models/tip.dart';
import 'package:nutri_flow/data/repositories/whole_list.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TipsRepository {
  TipsRepository(this._client);
  final SupabaseClient _client;

  Future<List<Tip>> fetchTips() async {
    final rows = await _client
        .from('tips')
        .select()
        .order('category', ascending: true)
        .order('id', ascending: true)
        .allRows();
    return [for (final r in rows) Tip.fromMap(r)];
  }

  Future<Tip> createTip(Tip tip) async {
    final row = await _client
        .from('tips')
        .insert(tip.toInsertMap())
        .select()
        .single();
    return Tip.fromMap(row);
  }

  Future<Tip> updateTip(Tip tip) async {
    final row = await _client
        .from('tips')
        .update(tip.toInsertMap())
        .eq('id', tip.id)
        .select()
        .single();
    return Tip.fromMap(row);
  }

  Future<void> deleteTip(String id) =>
      _client.from('tips').delete().eq('id', id);

  Future<List<MotivationalMessage>> fetchMotivationalMessages() async {
    final rows = await _client
        .from('motivational_messages')
        .select()
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .allRows();
    return [for (final r in rows) MotivationalMessage.fromMap(r)];
  }

  Future<MotivationalMessage> createMotivationalMessage(
    MotivationalMessage m,
  ) async {
    final row = await _client
        .from('motivational_messages')
        .insert(m.toInsertMap())
        .select()
        .single();
    return MotivationalMessage.fromMap(row);
  }

  Future<MotivationalMessage> updateMotivationalMessage(
    MotivationalMessage m,
  ) async {
    final row = await _client
        .from('motivational_messages')
        .update(m.toInsertMap())
        .eq('id', m.id)
        .select()
        .single();
    return MotivationalMessage.fromMap(row);
  }

  Future<void> deleteMotivationalMessage(String id) =>
      _client.from('motivational_messages').delete().eq('id', id);
}
