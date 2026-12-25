import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import '../../core/theme/app_theme.dart';
import '../measurement/measurement_screen.dart' show ForceGraphPainter;
import 'training_record.dart';
import 'training_repository.dart';
import '../../core/l10n.dart';

/// 그립별 훈련 기록 화면
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _repo = TrainingRepository.instance;

  /// null = 전체
  String? _filterGrip;
  Hand? _filterHand;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _repo,
      builder: (context, _) {
        final gripsWithData = _repo.gripsWithRecords
            .where((g) => _repo.recordsFor(g).isNotEmpty)
            .toList();
        if (_filterGrip != null && !gripsWithData.contains(_filterGrip)) {
          _filterGrip = null;
        }
        final records = _repo.recordsFor(_filterGrip, hand: _filterHand);

        return SafeArea(
          child: CustomScrollView(
            slivers: [
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'HISTORY',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 3,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(child: _buildFilter(gripsWithData)),
              const SliverToBoxAdapter(child: SizedBox(height: 8)),
              SliverToBoxAdapter(child: _buildHandFilter()),
              if (_filterGrip != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: _buildGripSummary(_filterGrip!, records),
                  ),
                )
              else if (gripsWithData.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: _buildBestTable(gripsWithData),
                  ),
                ),
              if (records.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      tr(
                        '아직 기록이 없습니다.\nMeasure 탭에서 그립을 고르고 측정하세요.',
                        'No records yet.\nPick a grip on the Measure tab and measure.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  // 한 번에 한 기록의 버튼만 열어 둔다.
                  sliver: SlidableAutoCloseBehavior(
                    child: SliverList.separated(
                      itemCount: records.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) => _buildRecordTile(records[i]),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilter(List<String> grips) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          _chip(tr('전체', 'All'), _filterGrip == null, () {
            setState(() => _filterGrip = null);
          }),
          for (final g in grips)
            _chip(
              gripLabel(g),
              _filterGrip == g,
              () => setState(() => _filterGrip = g),
            ),
        ],
      ),
    );
  }

  Widget _buildHandFilter() {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          _chip(tr('모든 손', 'All hands'), _filterHand == null, () {
            setState(() => _filterHand = null);
          }),
          for (final h in Hand.values)
            _chip(
              h.label,
              _filterHand == h,
              () => setState(() => _filterHand = h),
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }

  /// 전체 보기: 그립별 최고 기록 표
  Widget _buildBestTable(List<String> grips) {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BEST BY GRIP',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          for (final g in grips)
            InkWell(
              onTap: () => setState(() => _filterGrip = g),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(child: Text(gripLabel(g))),
                    Text(
                      _bestByHandText(g),
                      style: const TextStyle(
                        color: AppTheme.accent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// "왼손 30.1 · 오른손 31.2" 형태. 손 필터가 있으면 그 손만.
  String _bestByHandText(String grip) {
    if (_filterHand != null) {
      final best = _repo.bestPeakFor(grip, hand: _filterHand);
      return best == null ? '--' : '${best.toStringAsFixed(1)} kg';
    }

    final parts = <String>[];
    for (final h in Hand.values) {
      final best = _repo.bestPeakFor(grip, hand: h);
      if (best != null) parts.add('${h.label} ${best.toStringAsFixed(1)}');
    }
    // 손 정보가 없는 이전 기록만 있는 경우
    if (parts.isEmpty) {
      final best = _repo.bestPeakFor(grip);
      return best == null ? '--' : '${best.toStringAsFixed(1)} kg';
    }
    return '${parts.join(' · ')} kg';
  }

  /// 그립 하나 선택: 최고/최근/횟수 + 최고 하중 추이 그래프
  Widget _buildGripSummary(String grip, List<TrainingRecord> records) {
    final best = _repo.bestPeakFor(grip, hand: _filterHand);
    final latest = records.isEmpty ? null : records.first.peakKg;
    // 그래프는 오래된 기록 → 최근 기록 순서
    final trend = records.reversed.map((r) => r.peakKg).toList();

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _stat(
                'BEST',
                best == null ? '--' : '${best.toStringAsFixed(1)} kg',
              ),
              _stat(
                'LATEST',
                latest == null ? '--' : '${latest.toStringAsFixed(1)} kg',
              ),
              _stat('SESSIONS', '${records.length}'),
            ],
          ),
          if (trend.length >= 2) ...[
            const SizedBox(height: 16),
            Text(
              _filterHand == null
                  ? tr('PEAK TREND (모든 손)', 'PEAK TREND (all hands)')
                  : 'PEAK TREND',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 120,
              width: double.infinity,
              child: CustomPaint(painter: ForceGraphPainter(trend)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordTile(TrainingRecord r) {
    // 왼쪽으로 밀면 손 변경 / 삭제 버튼이 나온다.
    return Slidable(
      key: ValueKey(r.id),
      endActionPane: ActionPane(
        motion: const DrawerMotion(),
        extentRatio: 0.5,
        children: [
          SlidableAction(
            onPressed: (_) => _changeHand(r),
            backgroundColor: AppTheme.accent,
            foregroundColor: Colors.black,
            icon: Icons.back_hand_outlined,
            label: tr('손 변경', 'Hand'),
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(16),
            ),
          ),
          SlidableAction(
            onPressed: (_) => _confirmDelete(r),
            backgroundColor: AppTheme.danger,
            foregroundColor: Colors.white,
            icon: Icons.delete_outline,
            label: tr('삭제', 'Delete'),
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(16),
            ),
          ),
        ],
      ),
      child: _card(
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title(r),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_formatDate(r.startedAt)}  ·  SET ${_repo.setNumberOf(r)}'
                    '  ·  ${r.reps.length}${tr('회', ' reps')}  ·  ${_formatDuration(r.duration)}'
                    '${r.avgKg == null ? '' : '  ·  ${tr('평균', 'avg')} ${r.avgKg!.toStringAsFixed(1)} kg'}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  if (r.reps.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${tr('반복별 최대: ', 'Rep peaks: ')}'
                      '${r.reps.map((rep) => rep.peakKg.toStringAsFixed(1)).join(' / ')} kg',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Text(
              '${r.peakKg.toStringAsFixed(1)} kg',
              style: const TextStyle(
                color: AppTheme.accent,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeHand(TrainingRecord r) async {
    // 취소(null)와 '손 정보 지우기'를 구분하려고 레코드로 감싼다.
    final picked = await showDialog<({Hand? hand})>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(tr('손 변경', 'Change hand')),
        children: [
          for (final h in [...Hand.values, null])
            ListTile(
              title: Text(h?.label ?? tr('손 정보 지우기', 'Clear hand')),
              trailing: r.hand == h ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(context, (hand: h)),
            ),
        ],
      ),
    );
    if (picked != null) await _repo.setRecordHand(r.id, picked.hand);
  }

  Future<void> _confirmDelete(TrainingRecord r) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('기록 삭제', 'Delete record')),
        content: Text(
          tr(
            '${_title(r)} ${r.peakKg.toStringAsFixed(1)} kg 기록을 삭제할까요?',
            'Delete the ${_title(r)} ${r.peakKg.toStringAsFixed(1)} kg record?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('취소', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('삭제', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed == true) await _repo.deleteRecord(r.id);
  }

  Widget _card(Widget child) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }

  static String _title(TrainingRecord r) => r.hand == null
      ? gripLabel(r.grip)
      : '${gripLabel(r.grip)} · ${r.hand!.label}';

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _formatDate(DateTime d) =>
      '${d.year}.${_two(d.month)}.${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';

  static String _formatDuration(Duration d) {
    final s = d.inSeconds;
    return s < 60
        ? tr('$s초', '${s}s')
        : tr('${s ~/ 60}분 ${s % 60}초', '${s ~/ 60}m ${s % 60}s');
  }
}
