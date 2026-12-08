import SlidesCore
import SwiftUI

/// Preview (PRV-1, PRV-2): the slides as ProPresenter will show them, group by group in list
/// order, or the selected slide large. When nothing can be planned, a bar across the top says why.
///
/// Its keys act only while it has the focus (a click on a slide gives it, and taking it selects
/// the first slide when none is): Space shows the selected slide large or the grid again, ← and
/// → move from slide to slide across groups, Esc goes back to the grid. Selecting an entry in
/// the list scrolls to its group.
struct PreviewPane: View {
    @Environment(AppModel.self) private var model
    @FocusState private var hasFocus: Bool

    var body: some View {
        let preview = model.preview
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
                    if let large = preview.largeSlide {
                        LargeSlideView(slide: large, position: preview.position(of: large.id) ?? "") {
                            preview.closeLargeSlide()
                        }
                    } else {
                        SlideGrid(hasFocus: hasFocus) { hasFocus = true }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .focusable()
                .focused($hasFocus)
                .focusEffectDisabled()
                .onChange(of: hasFocus) { if hasFocus { preview.focused() } }
                // `Next Issue` went to a slide: the preview takes the keys.
                .onChange(of: preview.focusRequestCount) { hasFocus = true }
                .onKeyPress(.space) {
                    preview.toggleLargeSlide()
                    return .handled
                }
                .onKeyPress(.rightArrow) {
                    preview.selectNextSlide()
                    return .handled
                }
                .onKeyPress(.leftArrow) {
                    preview.selectPreviousSlide()
                    return .handled
                }
                .onKeyPress(.escape) {
                    guard preview.largeSlide != nil else { return .ignored }
                    preview.closeLargeSlide()
                    return .handled
                }
                Divider()
                PreviewFooter { hasFocus = true }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
        // ⌘= as well as the menu's ⌘+ (which needs Shift on most keyboards): a menu item holds one
        // shortcut, so the second sits on an invisible button.
        .background {
            Button("Larger Slides") { preview.enlargeThumbnails() }
                .keyboardShortcut("=")
                .disabled(!preview.canEnlargeThumbnails)
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
        .screenRegion("preview")
    }
}

/// The groups in one lazy scrolling column: each group's header pinned over its slides, which
/// flow in rows `thumbnailWidth` wide (never wider than the pane less its edges; the gaps take
/// what is left of a row). A picture is drawn only when its thumbnail comes into view.
private struct SlideGrid: View {
    let hasFocus: Bool
    /// A click on a slide gives the preview the focus.
    let takeFocus: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let preview = model.preview
        GeometryReader { pane in
            let width = preview.thumbnailWidth(inPane: pane.size.width)
            ScrollViewReader { scroller in
                ScrollView {
                    // 12 between a header and its slides (the selection ring fits in it); 12 under a
                    // group's last row and the next header's own 12: 24 between groups.
                    LazyVStack(alignment: .leading, spacing: 12, pinnedViews: [.sectionHeaders]) {
                        ForEach(Array(preview.groups.enumerated()), id: \.element.id) { place, group in
                            Section {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: width, maximum: width), spacing: 12, alignment: .top)],
                                          alignment: .leading, spacing: 20) {
                                    ForEach(group.slides) { slide in
                                        SlideThumbnail(slide: slide, width: width, color: group.color,
                                                       isSelected: preview.selectedSlide == slide.id, previewHasFocus: hasFocus,
                                                       select: { takeFocus(); preview.select(slide.id) },
                                                       showLarge: { takeFocus(); preview.showLarge(slide.id) })
                                            .id(PreviewModel.ScrollTarget.slide(slide.id))
                                    }
                                }
                                .padding(.horizontal, 20)
                                .screenRegion("preview.group.\(place + 1)")
                            } header: {
                                GroupHeader(group: group)
                                    .id(PreviewModel.ScrollTarget.group(group.id))
                                    .screenRegion("preview.header.\(place + 1)")
                            }
                        }
                    }
                    .padding(.bottom, 20)
                }
                .onAppear { scroll(scroller) }
                .onChange(of: preview.scrollTarget) { scroll(scroller) }
            }
        }
        .screenRegion("preview.grid")
    }

    /// Scrolls to the model's target, at once: a group's header to the top; a slide by way of its
    /// group (a slide far off isn't laid out yet, its group's section is), then only as far as it
    /// takes to show it.
    private func scroll(_ scroller: ScrollViewProxy) {
        guard let target = model.preview.scrollTarget else { return }
        switch target {
        case .group:
            scroller.scrollTo(target, anchor: .top)
        case .slide(let slide):
            scroller.scrollTo(PreviewModel.ScrollTarget.group(slide.entry), anchor: .top)
            DispatchQueue.main.async { scroller.scrollTo(target) }
        }
        model.preview.scrolled()
    }
}

/// Under the slides: the thumbnails' size (also ⌘+ and ⌘− in the View menu), or, while a slide is
/// shown large, the way back to the grid.
private struct PreviewFooter: View {
    /// Back in the grid, the preview keeps the focus.
    let takeFocus: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let preview = model.preview
        HStack(spacing: 8) {
            Spacer()
            if preview.largeSlide != nil {
                Button("Show All Slides") {
                    preview.closeLargeSlide()
                    takeFocus()
                }
            } else {
                Text("Slide size")
                    .foregroundStyle(.secondary)
                    // The slider says its name itself.
                    .accessibilityHidden(true)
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
