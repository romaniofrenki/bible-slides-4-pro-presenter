import SlidesCore
import SwiftUI

/// Preview (PRV-1, PRV-2): the slides as ProPresenter will show them, group by group in list
/// order, or the selected slide large. When nothing can be planned, a bar across the top says why.
///
/// Its keys act only while it has the focus (a click on a slide gives it): Space shows the
/// selected slide large or the grid again, ← and → move from slide to slide across groups, Esc
/// goes back to the grid. Selecting an entry in the list scrolls to its group.
struct PreviewPane: View {
    @Environment(AppModel.self) private var model
    @FocusState private var hasFocus: Bool

    var body: some View {
        VStack(spacing: 0) {
            if let notice = model.problemNotice {
                ProblemBar(notice: notice, edgeToEdge: true) { model.chooseThemeFile($0) }
                    .screenRegion("problem")
            }
            if let empty = model.previewEmptyText {
                Text(empty)
                    .foregroundStyle(.secondary)
                    .padding(20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Group {
                    if let large = model.preview.largeSlide {
                        LargeSlideView(slide: large, position: model.preview.position(of: large.id) ?? "")
                    } else {
                        SlideGrid(hasFocus: hasFocus) { hasFocus = true }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .focusable()
                .focused($hasFocus)
                .focusEffectDisabled()
                .onKeyPress(.space) {
                    model.preview.toggleLargeSlide()
                    return .handled
                }
                .onKeyPress(.rightArrow) {
                    model.preview.selectNextSlide()
                    return .handled
                }
                .onKeyPress(.leftArrow) {
                    model.preview.selectPreviousSlide()
                    return .handled
                }
                .onKeyPress(.escape) {
                    guard model.preview.largeSlide != nil else { return .ignored }
                    model.preview.closeLargeSlide()
                    return .handled
                }
                Divider()
                PreviewFooter()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
        .screenRegion("preview")
    }
}

/// The groups in one lazy scrolling grid: each group's header pinned over its slides, the
/// thumbnails `thumbnailWidth` wide (the gaps take what is left of a row). A picture is drawn
/// only when its thumbnail comes into view.
private struct SlideGrid: View {
    let hasFocus: Bool
    /// A click on a slide gives the preview the focus.
    let takeFocus: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let preview = model.preview
        let width = preview.thumbnailWidth
        ScrollViewReader { scroller in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12, pinnedViews: [.sectionHeaders]) {
                    ForEach(Array(preview.groups.enumerated()), id: \.element.id) { place, group in
                        Section {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: width, maximum: width), spacing: 12, alignment: .top)],
                                      alignment: .leading, spacing: 12) {
                                ForEach(group.slides) { slide in
                                    SlideThumbnail(slide: slide, width: width, color: group.color,
                                                   isSelected: preview.selectedSlide == slide.id, previewHasFocus: hasFocus,
                                                   select: { takeFocus(); preview.select(slide.id) },
                                                   showLarge: { takeFocus(); preview.select(slide.id); preview.toggleLargeSlide() })
                                        .id(PreviewModel.ScrollTarget.slide(slide.id))
                                }
                            }
                            // Room for the selection ring around the slides at the edges.
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            .screenRegion("preview.group.\(place + 1)")
                        } header: {
                            GroupHeader(group: group)
                                .id(PreviewModel.ScrollTarget.group(group.id))
                                .screenRegion("preview.header.\(place + 1)")
                        }
                    }
                }
                .padding(.bottom, 12)
            }
            .onAppear { scroll(scroller) }
            .onChange(of: preview.scrollTarget) { scroll(scroller) }
        }
        .screenRegion("preview.grid")
    }

    /// Scrolls to the model's target, at once: a group's header to the top, a slide only as far
    /// as it takes to show it.
    private func scroll(_ scroller: ScrollViewProxy) {
        guard let target = model.preview.scrollTarget else { return }
        switch target {
        case .group: scroller.scrollTo(target, anchor: .top)
        case .slide: scroller.scrollTo(target)
        }
        model.preview.scrolled()
    }
}

/// Under the slides: the thumbnails' size (also ⌘+ and ⌘− in the View menu), or, while a slide is
/// shown large, the way back to the grid.
private struct PreviewFooter: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let preview = model.preview
        HStack(spacing: 8) {
            Spacer()
            if preview.largeSlide != nil {
                Button("Show All Slides") { preview.closeLargeSlide() }
            } else {
                Text("Slide size")
                    .foregroundStyle(.secondary)
                Slider(value: Binding(get: { preview.thumbnailWidth }, set: { preview.setThumbnailWidth($0) }),
                       in: PreviewModel.thumbnailWidths) {
                    Text("Slide size")
                }
                .labelsHidden()
                .frame(width: 160)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .screenRegion("preview.footer")
    }
}
