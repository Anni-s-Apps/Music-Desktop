import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import '../provider/simp_home_provider.dart';
import './widgets/simp_charts_widget.dart';
import './widgets/simp_mood_and_genre_widget.dart';
import './widgets/simp_quick_picks_widget.dart';
import './widgets/simp_section_widget.dart';
import '../../../../widgets/global_pull_refresh.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class SimpHomeScreen extends StatefulWidget {
  const SimpHomeScreen({super.key});

  @override
  State<SimpHomeScreen> createState() => _SimpHomeScreenState();
}

class _SimpHomeScreenState extends State<SimpHomeScreen>
    with AutomaticKeepAliveClientMixin {
  late final SimpHomeProvider _provider;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _provider = SimpHomeProvider();
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return ChangeNotifierProvider<SimpHomeProvider>.value(
      value: _provider,
      child: Consumer<SimpHomeProvider>(
        builder: (context, provider, _) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            body: GlobalPullRefresh(
              onRefresh: () => provider.loadAllHomeData(isRefresh: true),
              child: CustomScrollView(
                slivers: [
                  const SliverToBoxAdapter(child: SizedBox(height: 8)),

                  if (provider.isLoading && provider.homeItemList.isEmpty)
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 250,
                        child: Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: context.appColors.primaryAccent,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    // Dynamic Auto-Loaded Home Feed Shelves Only
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final homeItem = provider.homeItemList[index];

                          if (homeItem.isColumnGrid) {
                            return SimpQuickPicksWidget(item: homeItem);
                          }
                          return SimpSectionWidget(item: homeItem);
                        },
                        childCount: provider.homeItemList.length,
                      ),
                    ),

                    // New Releases Section
                    if (provider.newReleases.isNotEmpty)
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final releaseItem = provider.newReleases[index];
                            return SimpSectionWidget(item: releaseItem);
                          },
                          childCount: provider.newReleases.length,
                        ),
                      ),

                    // Moods & Moments + Genres Section
                    if (provider.moodAndGenres != null && provider.moodAndGenres!.isNotEmpty)
                      SliverToBoxAdapter(
                        child: SimpMoodAndGenreWidget(
                          moodAndGenres: provider.moodAndGenres!,
                        ),
                      ),

                    // Top Charts & Top Artists Section
                    const SliverToBoxAdapter(
                      child: SimpChartsWidget(),
                    ),

                    // End Of Page Indicator
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Column(
                          children: [
                            AppIcon(
                              AppIcons.musicNote,
                              size: 24,
                              color: context.appColors.borderColorSubtle,
                            ),
                            SizedBox(height: 6),
                            Text(
                              tr.tYouReAllCaught,
                              style: TextStyle(
                                color: context.appColors.text.tertiary,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

