import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bangla_digits.dart';
import '../../../core/widgets/ds.dart';
import '../data/bcs_api.dart';
import '../data/bcs_models.dart';
import 'bcs_async.dart';
import 'bcs_format.dart';
import 'subject_pyq_screen.dart';

/// One subject's topics against the past BCS papers, like the "টপিক ভিত্তিক
/// প্রশ্ন বিশ্লেষণ" tables in guide books, sized for a phone:
/// - ভাগে ভাগে: one column per run of papers (newest run always full), with
///   a trend that compares the newest run with the ones before it.
/// - প্রতি বিসিএস: one column per paper of the picked run (or all of them,
///   scrolling sideways).
/// Cells are shaded by how many questions came. Tapping a cell opens those
/// questions; tapping a column heading sorts by it.
class PyqChartScreen extends ConsumerStatefulWidget {
  final String subject;
  final String initialPart;

  const PyqChartScreen({
    required this.subject,
    this.initialPart = '',
    super.key,
  });

  @override
  ConsumerState<PyqChartScreen> createState() => _PyqChartScreenState();
}

enum _View { chunks, editions }

/// A column: its heading and the papers it counts.
class _Col {
  final String label;
  final List<int> editions;

  const _Col(this.label, this.editions);
}

/// Sort by the total column, by syllabus order, or by column [_sort].
const _byTotal = -1;
const _bySyllabus = -2;

class _PyqChartScreenState extends ConsumerState<PyqChartScreen> {
  _View _view = _View.chunks;
  late String _part = widget.initialPart;

  /// The run shown in প্রতি বিসিএস, counted from the newest; -1 for all.
  int _run = 0;
  int _sort = _byTotal;

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(bcsPyqIndexProvider);
    final title = '${widget.subject} · টপিক চার্ট';
    return BcsAsync(
      title: title,
      value: index,
      onRetry: () => ref.invalidate(bcsPaperExamsProvider),
      builder: (index) {
        final subject = index.subjects
            .where((s) => s.label == widget.subject)
            .firstOrNull;
        if (subject == null || index.editions.isEmpty) {
          return Scaffold(
            backgroundColor: AppColors.canvas,
            appBar: DsHeader(title: title),
            body: Center(
              child: Text(
                'এই বিষয়ে এখনো কোনো প্রশ্ন নেই।',
                style: dsText(14, color: AppColors.muted),
              ),
            ),
          );
        }
        return _page(context, index, subject, title);
      },
    );
  }

  Widget _page(
    BuildContext context,
    PyqIndex index,
    PyqSubject subject,
    String title,
  ) {
    final editions = index.editions;
    final chunks = pyqChunks(editions);
    final runs = chunks.reversed.toList(); // newest first
    final run = _run >= runs.length ? 0 : _run;

    final columns = switch (_view) {
      _View.chunks => [for (final c in chunks) _Col(chunkLabel(c), c)],
      _View.editions => [
        for (final n in run < 0 ? editions : runs[run]) _Col(bn(n), [n]),
      ],
    };
    final scope = [for (final c in columns) ...c.editions];
    final showTrend = _view == _View.chunks && chunks.length > 1;
    final sort = _sort >= columns.length ? _byTotal : _sort;

    final parts = subject.parts;
    final part = parts.contains(_part) ? _part : '';
    final topics = [
      for (final t in subject.topics)
        if (part.isEmpty || t.part == part)
          if (t.countIn(scope) > 0) t,
    ];
    int value(PyqTopic t, int col) => t.countIn(columns[col].editions);
    int syllabus(PyqTopic a, PyqTopic b) => a.partOrder != b.partOrder
        ? a.partOrder.compareTo(b.partOrder)
        : a.order != b.order
        ? a.order.compareTo(b.order)
        : a.name.compareTo(b.name);
    topics.sort((a, b) {
      if (sort == _bySyllabus) return syllabus(a, b);
      final d = sort == _byTotal
          ? b.countIn(scope).compareTo(a.countIn(scope))
          : value(b, sort).compareTo(value(a, sort));
      if (d != 0) return d;
      final t = b.countIn(scope).compareTo(a.countIn(scope));
      return t != 0 ? t : syllabus(a, b);
    });

    final groups = <(String, List<PyqTopic>)>[
      if (part.isNotEmpty || parts.length < 2)
        ('', topics)
      else
        for (final p in [...parts, ''])
          (p, topics.where((t) => t.part == p).toList()),
    ].where((g) => g.$2.isNotEmpty).toList();

    var maxCell = 0;
    for (final t in topics) {
      for (var c = 0; c < columns.length; c++) {
        final v = value(t, c);
        if (v > maxCell) maxCell = v;
      }
    }

    final table = _Table(
      columns: columns,
      groups: groups,
      maxCell: maxCell,
      sort: sort,
      showTrend: showTrend,
      chunks: chunks,
      onSort: (s) => setState(() => _sort = s),
    );

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: DsHeader(
        title: title,
        subtitle: editions.length == 1
            ? editionName(editions.first)
            : '${bn(editions.first)}–${bnOrdinal(editions.last)} বিসিএস · '
                  '${bn(editions.length)}টি প্রশ্নপত্র',
        bordered: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          DsSegmented<_View>(
            items: const [
              (_View.chunks, 'ভাগে ভাগে', null),
              (_View.editions, 'প্রতি বিসিএস', null),
            ],
            value: _view,
            onChanged: (v) => setState(() {
              _view = v;
              _sort = _byTotal;
            }),
          ),
          if (parts.length > 1) ...[
            const SizedBox(height: 10),
            _chips([
              for (final p in ['', ...parts])
                (p.isEmpty ? 'সব অংশ' : p, part == p, () => _part = p),
            ]),
          ],
          if (_view == _View.editions && runs.length > 1) ...[
            const SizedBox(height: 10),
            _chips([
              for (final (i, r) in runs.indexed)
                (
                  chunkLabel(r),
                  run == i,
                  () {
                    _run = i;
                    _sort = _byTotal;
                  },
                ),
              (
                'সব',
                run < 0,
                () {
                  _run = -1;
                  _sort = _byTotal;
                },
              ),
            ]),
          ],
          const SizedBox(height: 12),
          if (topics.isEmpty)
            DsCard(
              child: Text(
                'এই অংশে কোনো প্রশ্ন নেই।',
                style: dsText(14, color: AppColors.muted),
              ),
            )
          else
            DsCard(padding: EdgeInsets.zero, child: table),
          const SizedBox(height: 10),
          Text(
            [
              'ঘরে চাপলে সেই প্রশ্নগুলো খুলবে। কলামের নামে চাপলে সেটা ধরে সাজাবে, '
                  '"টপিক"-এ চাপলে সিলেবাসের ক্রমে।',
              if (showTrend)
                'প্রবণতা: সর্বশেষ ভাগে (${chunkLabel(chunks.last)}) প্রতি '
                    'বিসিএস-এ আগের চেয়ে বেশি এলে ▲, কম এলে ▼। আগে কখনো না '
                    'এলে "নতুন"।',
            ].join('\n'),
            style: dsText(12, color: AppColors.muted, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _chips(List<(String, bool, VoidCallback)> chips) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, (label, selected, pick)) in chips.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            DsChip(
              label: label,
              selected: selected,
              height: 34,
              onTap: () => setState(pick),
            ),
          ],
        ],
      ),
    );
  }
}

const _nameWidth = 132.0;
const _cellWidth = 50.0;
const _totalWidth = 52.0;
const _trendWidth = 50.0;
const _headHeight = 40.0;
const _partHeight = 34.0;
const _rowHeight = 44.0;
const _sumHeight = 36.0;

/// The table: topic names fixed on the left, numbers scrolling sideways
/// when they don't fit. Both halves are built from the same row list so
/// their heights line up.
class _Table extends StatelessWidget {
  final List<_Col> columns;
  final List<(String, List<PyqTopic>)> groups;
  final int maxCell;
  final int sort;
  final bool showTrend;
  final List<List<int>> chunks;
  final ValueChanged<int> onSort;

  const _Table({
    required this.columns,
    required this.groups,
    required this.maxCell,
    required this.sort,
    required this.showTrend,
    required this.chunks,
    required this.onSort,
  });

  List<int> get _scope => [for (final c in columns) ...c.editions];

  @override
  Widget build(BuildContext context) {
    final left = <Widget>[];
    final right = <Widget>[];
    final split = groups.length > 1;

    left.add(
      _headCell(
        'টপিক',
        width: _nameWidth,
        selected: sort == _bySyllabus,
        align: Alignment.centerLeft,
        onTap: () => onSort(_bySyllabus),
      ),
    );
    right.add(
      Row(
        children: [
          for (final (i, c) in columns.indexed)
            _headCell(
              c.label,
              width: _cellWidth,
              selected: sort == i,
              onTap: () => onSort(i),
            ),
          _headCell(
            'মোট',
            width: _totalWidth,
            selected: sort == _byTotal,
            onTap: () => onSort(_byTotal),
          ),
          if (showTrend) _headCell('প্রবণতা', width: _trendWidth),
        ],
      ),
    );

    for (final (name, topics) in groups) {
      if (split) {
        left.add(
          _band(
            height: _partHeight,
            width: _nameWidth,
            child: Text(
              name.isEmpty ? 'অন্যান্য' : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: dsText(13, weight: FontWeight.w700),
            ),
          ),
        );
        right.add(_band(height: _partHeight, width: _rightWidth));
      }
      for (final t in topics) {
        left.add(_nameCell(context, t));
        right.add(_topicCells(context, t));
      }
      if (split) {
        left.add(_sumName('মোট', _sumHeight));
        right.add(_sumCells(topics));
      }
    }
    final all = [for (final g in groups) ...g.$2];
    left.add(_sumName(split ? 'সব মিলিয়ে' : 'মোট', _sumHeight, strong: true));
    right.add(_sumCells(all, strong: true));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: const BoxDecoration(
            border: Border(right: BorderSide(color: AppColors.line)),
          ),
          child: Column(children: left),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: right,
            ),
          ),
        ),
      ],
    );
  }

  double get _rightWidth =>
      columns.length * _cellWidth + _totalWidth + (showTrend ? _trendWidth : 0);

  Widget _headCell(
    String label, {
    required double width,
    bool selected = false,
    Alignment align = Alignment.center,
    VoidCallback? onTap,
  }) {
    final text = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: dsText(
              11.5,
              weight: FontWeight.w700,
              color: selected ? AppColors.brand : AppColors.ink2,
            ),
          ),
        ),
        if (selected)
          const Icon(LucideIcons.arrowDown, size: 11, color: AppColors.brand),
      ],
    );
    final cell = Container(
      width: width,
      height: _headHeight,
      alignment: align,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: const BoxDecoration(
        color: AppColors.sunken,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: text,
    );
    return onTap == null ? cell : InkWell(onTap: onTap, child: cell);
  }

  Widget _band({required double height, required double width, Widget? child}) {
    return Container(
      width: width,
      height: height,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      color: AppColors.canvas,
      child: child,
    );
  }

  Widget _nameCell(BuildContext context, PyqTopic t) {
    return InkWell(
      onTap: () => context.push(pyqTopicPath(t, const {})),
      child: Container(
        width: _nameWidth,
        height: _rowHeight,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.lineSoft)),
        ),
        child: Text(
          t.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: dsText(12.5, weight: FontWeight.w600, height: 1.2),
        ),
      ),
    );
  }

  Widget _topicCells(BuildContext context, PyqTopic t) {
    return Container(
      height: _rowHeight,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lineSoft)),
      ),
      child: Row(
        children: [
          for (final c in columns)
            _heatCell(context, t, c.editions, t.countIn(c.editions)),
          SizedBox(
            width: _totalWidth,
            child: Center(
              child: Text(
                bn(t.countIn(_scope)),
                style: dsText(13.5, weight: FontWeight.w700),
              ),
            ),
          ),
          if (showTrend) SizedBox(width: _trendWidth, child: _trend(t)),
        ],
      ),
    );
  }

  Widget _heatCell(
    BuildContext context,
    PyqTopic t,
    List<int> editions,
    int v,
  ) {
    if (v == 0) {
      return SizedBox(
        width: _cellWidth,
        child: Center(
          child: Text('–', style: dsText(13, color: AppColors.subtle)),
        ),
      );
    }
    final ratio = maxCell == 0 ? 0.0 : v / maxCell;
    final color = Color.lerp(AppColors.brandSoft, AppColors.brand, ratio)!;
    return SizedBox(
      width: _cellWidth,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => context.push(pyqTopicPath(t, editions.toSet())),
            child: Center(
              child: Text(
                bn(v),
                style: dsText(
                  13.5,
                  weight: FontWeight.w700,
                  color: ratio > 0.5 ? Colors.white : AppColors.brandStrong,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The newest run against the runs before it, per paper so a short
  /// oldest run doesn't skew it. A swing of less than one question over
  /// the newest run counts as steady.
  Widget _trend(PyqTopic t) {
    final latest = chunks.last;
    final before = [for (final c in chunks.take(chunks.length - 1)) ...c];
    final nowCount = t.countIn(latest);
    final beforeCount = t.countIn(before);
    if (beforeCount == 0 && nowCount > 0) {
      return Center(
        child: Text(
          'নতুন',
          style: dsText(11.5, weight: FontWeight.w700, color: AppColors.accent),
        ),
      );
    }
    final now = nowCount / latest.length;
    final then = beforeCount / before.length;
    final swing = (now - then) * latest.length;
    final (icon, color) = swing >= 1 && now >= then * 1.3
        ? (LucideIcons.trendingUp, AppColors.success)
        : swing <= -1 && now <= then * 0.7
        ? (LucideIcons.trendingDown, AppColors.danger)
        : (LucideIcons.minus, AppColors.subtle);
    return Center(child: Icon(icon, size: 16, color: color));
  }

  Widget _sumName(String label, double height, {bool strong = false}) {
    return Container(
      width: _nameWidth,
      height: height,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      color: strong ? AppColors.sunken : AppColors.paper,
      child: Text(
        label,
        style: dsText(
          12.5,
          weight: FontWeight.w700,
          color: strong ? AppColors.ink : AppColors.ink2,
        ),
      ),
    );
  }

  Widget _sumCells(List<PyqTopic> topics, {bool strong = false}) {
    int sum(List<int> editions) =>
        topics.fold(0, (s, t) => s + t.countIn(editions));
    final style = dsText(
      13,
      weight: FontWeight.w700,
      color: strong ? AppColors.ink : AppColors.ink2,
    );
    return Container(
      height: _sumHeight,
      color: strong ? AppColors.sunken : AppColors.paper,
      child: Row(
        children: [
          for (final c in columns)
            SizedBox(
              width: _cellWidth,
              child: Center(child: Text(bn(sum(c.editions)), style: style)),
            ),
          SizedBox(
            width: _totalWidth,
            child: Center(child: Text(bn(sum(_scope)), style: style)),
          ),
          if (showTrend) const SizedBox(width: _trendWidth),
        ],
      ),
    );
  }
}
