import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/banner_api.dart';
import '../../../core/di/injection.dart';

class HomeBannerSlider extends StatefulWidget {
  const HomeBannerSlider({super.key});

  @override
  State<HomeBannerSlider> createState() => _HomeBannerSliderState();
}

class _HomeBannerSliderState extends State<HomeBannerSlider> {
  final _api = getIt<BannerApi>();
  final _controller = CarouselSliderController();

  List<Map<String, dynamic>> _banners = [];
  bool   _loading  = true;
  int    _current  = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _api.getBanners();
      if (mounted) setState(() { _banners = data; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onTap(String? url) async {
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Container(
        height: 160,
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        decoration: BoxDecoration(
          color:        const Color(0xFF1A1035),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Center(
          child: CircularProgressIndicator(
              color: Color(0xFFFFD700), strokeWidth: 2),
        ),
      );
    }

    if (_banners.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        CarouselSlider.builder(
          carouselController: _controller,
          itemCount:           _banners.length,
          options: CarouselOptions(
            height:           90,
            viewportFraction: 1.0,
            enlargeCenterPage: false,
            enlargeFactor:    0.15,
            autoPlay:         true,
            autoPlayInterval: const Duration(seconds: 4),
            autoPlayAnimationDuration: const Duration(milliseconds: 600),
            autoPlayCurve:    Curves.easeInOut,
            onPageChanged:    (i, _) => setState(() => _current = i),
          ),
          itemBuilder: (_, i, __) {
            final banner = _banners[i];
            final url    = banner['image_url'] as String? ?? '';
            final link   = banner['link_url']  as String?;
            final title  = banner['title']     as String?;

            return GestureDetector(
              onTap: () => _onTap(link),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color:      Colors.black.withOpacity(0.4),
                      blurRadius: 12,
                      offset:     const Offset(0, 4),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Banner image
                    CachedNetworkImage(
                      imageUrl:    url,
                      fit:         BoxFit.contain,
                      placeholder: (_, __) => Container(
                        color: const Color(0xFF1A1035),
                        child: const Center(
                          child: CircularProgressIndicator(
                              color: Color(0xFFFFD700), strokeWidth: 2),
                        ),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        color: const Color(0xFF1A1035),
                        child: const Icon(Icons.image_not_supported,
                            color: Colors.white24, size: 40),
                      ),
                    ),

                    // Gradient overlay
                    Positioned(
                      bottom: 0, left: 0, right: 0,
                      child: Container(
                        height: 60,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin:  Alignment.topCenter,
                            end:    Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.7),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Title
                    if (title != null && title.isNotEmpty)
                      Positioned(
                        bottom: 10, left: 14, right: 14,
                        child: Text(
                          title,
                          style: const TextStyle(
                            color:      Colors.white,
                            fontSize:   13,
                            fontWeight: FontWeight.bold,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 4),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),

                    // Tap indicator for linked banners
                    if (link != null && link.isNotEmpty)
                      Positioned(
                        top: 10, right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color:        Colors.black45,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.open_in_new,
                                  color: Colors.white70, size: 10),
                              SizedBox(width: 3),
                              Text('Tap',
                                  style: TextStyle(
                                      color:    Colors.white70,
                                      fontSize: 9)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),

        // Page indicator dots
        if (_banners.length > 1) ...[
          const SizedBox(height: 10),
          AnimatedSmoothIndicator(
            activeIndex: _current,
            count:       _banners.length,
            effect: const WormEffect(
              dotHeight:    6,
              dotWidth:     6,
              activeDotColor: Color(0xFFFFD700),
              dotColor:       Color(0xFF2D1B4E),
              spacing:        5,
            ),
          ),
        ],
      ],
    );
  }
}
