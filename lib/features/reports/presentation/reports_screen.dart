import 'package:flutter/material.dart';

import '../data/report_repository.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const Color green = Color(0xFF176B4D);
  static const Color cream = Color(0xFFFFF9F0);

  int _days = 7;
  bool _loading = true;
  ReportData? _report;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await ReportRepository.instance.getReport(days: _days);

      if (!mounted) return;

      setState(() {
        _report = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _money(double value) => '₹${value.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        title: const Text('Sales & Analytics'),
        backgroundColor: cream,
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh reports',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 42,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Could not load reports:\n$_error',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _load,
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : _report == null
          ? const Center(child: Text('No report data available.'))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Business performance overview',
                    style: TextStyle(color: Colors.black54),
                  ),
                  const SizedBox(height: 14),

                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 7, label: Text('7 Days')),
                      ButtonSegment(value: 30, label: Text('30 Days')),
                      ButtonSegment(value: 0, label: Text('All Time')),
                    ],
                    selected: {_days},
                    onSelectionChanged: (value) {
                      setState(() {
                        _days = value.first;
                      });
                      _load();
                    },
                  ),

                  const SizedBox(height: 18),
                  _metricGrid(_report!),
                  const SizedBox(height: 22),

                  _sectionTitle('Revenue Trend'),
                  const SizedBox(height: 10),
                  _revenueChart(_report!),
                  const SizedBox(height: 22),

                  _sectionTitle('Best-Selling Items'),
                  const SizedBox(height: 8),
                  _bestSellers(_report!),
                  const SizedBox(height: 22),

                  _sectionTitle('Payment Breakdown'),
                  const SizedBox(height: 8),
                  _payments(_report!),
                  const SizedBox(height: 22),

                  _sectionTitle('Inventory Overview'),
                  const SizedBox(height: 8),
                  _inventoryOverview(_report!),
                  const SizedBox(height: 16),

                  const Text(
                    'Note: Revenue includes paid orders only. '
                    'Estimated ingredient cost and gross profit '
                    'use the unit costs and recipe quantities '
                    'currently saved in Inventory. They exclude '
                    'rent, salaries, taxes and other operating '
                    'expenses.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
    );
  }

  Widget _metricGrid(ReportData report) {
    final metrics = [
      _Metric('Revenue', _money(report.revenue), Icons.currency_rupee, green),
      _Metric(
        'Paid Orders',
        '${report.orderCount}',
        Icons.receipt_long,
        Colors.blue,
      ),
      _Metric(
        'Average Order',
        _money(report.averageOrderValue),
        Icons.shopping_bag,
        Colors.deepPurple,
      ),
      _Metric(
        'Est. Gross Profit',
        _money(report.estimatedGrossProfit),
        Icons.trending_up,
        Colors.teal,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: metrics.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.65,
      ),
      itemBuilder: (context, index) {
        final metric = metrics[index];

        return Card(
          elevation: 1,
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(metric.icon, color: metric.color),
                const SizedBox(height: 7),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    metric.value,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 19,
                    ),
                  ),
                ),
                Text(
                  metric.label,
                  style: const TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _revenueChart(ReportData report) {
    final maxValue = report.dailyRevenue.fold<double>(
      0,
      (a, b) => a > b ? a : b,
    );

    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: SizedBox(
          height: 160,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(report.dailyRevenue.length, (index) {
              final value = report.dailyRevenue[index];

              final double height = maxValue <= 0
                  ? 4.0
                  : (value / maxValue * 105).clamp(4.0, 105.0).toDouble();

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        value >= 1000
                            ? '${(value / 1000).toStringAsFixed(1)}k'
                            : value.toStringAsFixed(0),
                        style: const TextStyle(
                          fontSize: 9,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        height: height,
                        decoration: BoxDecoration(
                          color: green,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        report.dailyLabels[index],
                        style: const TextStyle(
                          fontSize: 9,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _bestSellers(ReportData report) {
    if (report.bestSellingItems.isEmpty) {
      return _emptyCard('No paid order items for this period.');
    }

    return Card(
      color: Colors.white,
      child: Column(
        children: report.bestSellingItems.entries.map((entry) {
          return ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFE5F2EB),
              child: Icon(Icons.restaurant, color: green),
            ),
            title: Text(entry.key),
            trailing: Text(
              '${entry.value} sold',
              style: const TextStyle(fontWeight: FontWeight.bold, color: green),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _payments(ReportData report) {
    if (report.paymentBreakdown.isEmpty) {
      return _emptyCard('No payment data for this period.');
    }

    final entries = report.paymentBreakdown.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      color: Colors.white,
      child: Column(
        children: entries.map((entry) {
          return ListTile(
            leading: const Icon(Icons.payments_outlined, color: green),
            title: Text(entry.key),
            trailing: Text(
              _money(entry.value),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _inventoryOverview(ReportData report) {
    return Card(
      color: Colors.white,
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.inventory_2_outlined, color: green),
            title: const Text('Current inventory value'),
            trailing: Text(
              _money(report.inventoryValue),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.warning_amber, color: Colors.orange),
            title: const Text('Low stock items'),
            trailing: Text('${report.lowStockCount}'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.remove_shopping_cart, color: Colors.red),
            title: const Text('Out of stock items'),
            trailing: Text('${report.outOfStockCount}'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.receipt_long, color: Colors.blue),
            title: const Text('Estimated ingredient cost'),
            trailing: Text(_money(report.estimatedIngredientCost)),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(String message) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Text(message, style: const TextStyle(color: Colors.black54)),
      ),
    );
  }
}

class _Metric {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _Metric(this.label, this.value, this.icon, this.color);
}
