//
//  SettingsPage.swift
//  iina
//
//  Created by Hechen Li on 6/22/24.
//  Copyright © 2024 lhc. All rights reserved.
//

import Cocoa

fileprivate let ui = SettingsUIHelper.sharedUI


protocol SettingsContainer {
  var itemID: Int { get }
  func makeView() -> NSView
  func getChildren() -> [any SettingsContainer]
  func registerSearchEntry(context: SettingsSearch.Context)
}

extension SettingsContainer {
  func getChildren() -> [any SettingsContainer] { [] }
  func registerSearchEntry(context: SettingsSearch.Context) { }

  func find(where predicate: (any SettingsContainer) -> Bool) -> SettingsContainer? {
    if predicate(self) {
      return self
    }
    for item in getChildren() {
      if let res = item.find(where: predicate) {
        return res
      }
    }
    return nil
  }
}


enum SettingsContainerUUID {
  static private var counter: Int = 70000
  static func next() -> Int {
    counter += 1
    return counter
  }
}


class SettingsView: NSView {
  private var tag_: Int

  override var tag: Int {
    get { tag_ }
    set { tag_ = newValue }
  }

  init(tag: Int) {
    self.tag_ = tag
    super.init(frame: .zero)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }
}


@resultBuilder
struct SettingsViewsBuilder {
  static func buildExpression(_ expression: SettingsSection) -> [SettingsSection] {
    [expression]
  }

  static func buildExpression(_ expression: [SettingsSection]) -> [SettingsSection] {
    expression
  }

  static func buildBlock(_ components: [SettingsSection]...) -> [SettingsSection] {
    components.flatMap { $0 }
  }

  static func buildOptional(_ component: [SettingsSection]?) -> [SettingsSection] {
    component ?? []
  }
}

@resultBuilder
struct SettingsItemsBuilder {
  static func buildBlock(_ components: [SettingsItem.Base]...) -> [SettingsItem.Base] {
    return components.flatMap { $0 }
  }

  static func buildExpression(_ expression: SettingsItem.Base) -> [SettingsItem.Base] {
    [expression]
  }

  static func buildOptional(_ component: [SettingsItem.Base]?) -> [SettingsItem.Base] {
    return component ?? []
  }

  static func buildLimitedAvailability(_ component: [SettingsItem.Base]) -> [SettingsItem.Base] {
    component
  }
}

@resultBuilder
struct SettingsSubItemsBuilder {
  static func buildBlock(_ components: SettingsItem.Base...) -> [SettingsItem.Base] {
    for component in components {
      component.controlSize = .small
    }
    return components
  }
}

@resultBuilder
struct SettingsSubListBuilder {
  static func buildBlock(_ components: SettingsItem.Base...) -> SettingsSubList {
    return SettingsSubList(components)
  }
}

@resultBuilder
struct SettingsSectionBuilder {
  static func buildExpression(_ expression: SettingsContainer) -> [SettingsContainer] {
    [expression]
  }

  static func buildBlock(_ components: [SettingsContainer]...) -> [SettingsContainer] {
    components.flatMap { $0 }
  }

  static func buildOptional(_ component: [SettingsContainer]?) -> [SettingsContainer] {
    component ?? []
  }

  static func buildLimitedAvailability(_ component: [SettingsContainer]) -> [SettingsContainer] {
    component
  }
}


class SettingsPage {
  var identifier: String { "" }
  var title: String { "" }
  var localizationTable: String { "" }
  var image: NSImage { NSImage() }
  var helpInfo: String? { nil }
  var sectionSpacing: CGFloat { 16 }
  var showSubSections: Bool { true }

  let symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 18, weight: .bold)

  private struct SidebarBadgeSpec {
    let symbols: [String]
    let topHex: UInt32
    let bottomHex: UInt32
    let pointSize: CGFloat
  }

  private static let sidebarBadgeSpecs: [String: SidebarBadgeSpec] = [
    "general": SidebarBadgeSpec(symbols: ["gearshape.fill", "gear"], topHex: 0x8E8E93, bottomHex: 0x636366, pointSize: 13),
    "ui": SidebarBadgeSpec(symbols: ["macwindow"], topHex: 0x5E5CE6, bottomHex: 0x3634A3, pointSize: 12),
    "video": SidebarBadgeSpec(symbols: ["play.tv.fill", "photo.tv"], topHex: 0xAF52DE, bottomHex: 0x8944AB, pointSize: 11.5),
    "audio": SidebarBadgeSpec(symbols: ["speaker.wave.2.fill", "waveform"], topHex: 0xFF3B30, bottomHex: 0xD70015, pointSize: 12),
    "subtitles": SidebarBadgeSpec(symbols: ["captions.bubble.fill", "captions.bubble"], topHex: 0xFF9500, bottomHex: 0xD97700, pointSize: 12),
    "network": SidebarBadgeSpec(symbols: ["globe"], topHex: 0x0A84FF, bottomHex: 0x0055D4, pointSize: 12.5),
    "control": SidebarBadgeSpec(symbols: ["computermouse.fill", "computermouse", "command"], topHex: 0x32ADE6, bottomHex: 0x0071A4, pointSize: 12.5),
    "key.bindings": SidebarBadgeSpec(symbols: ["keyboard.fill", "keyboard"], topHex: 0x6E6E73, bottomHex: 0x48484A, pointSize: 11),
    "advanced": SidebarBadgeSpec(symbols: ["flask.fill", "flask", "slider.horizontal.3"], topHex: 0x30B0C7, bottomHex: 0x1C7C91, pointSize: 12),
    "plugin": SidebarBadgeSpec(symbols: ["puzzlepiece.extension.fill", "puzzlepiece.extension", "puzzlepiece.fill", "puzzlepiece"], topHex: 0x34C759, bottomHex: 0x248A3D, pointSize: 12),
    "utilities": SidebarBadgeSpec(symbols: ["wrench.and.screwdriver.fill", "wrench.and.screwdriver"], topHex: 0x4B7BEC, bottomHex: 0x2D5BE3, pointSize: 11.5),
  ]

  /// Renders a macOS System Settings-style rounded-square colored badge icon for the sidebar.
  lazy var sidebarIcon: NSImage = {
    guard let spec = Self.sidebarBadgeSpecs[identifier] else {
      return image
    }
    return Self.coloredSidebarIcon(
      spec.symbols,
      topColor: Self.srgbColor(spec.topHex),
      bottomColor: Self.srgbColor(spec.bottomHex),
      pointSize: spec.pointSize
    )
  }()

  private static func srgbColor(_ hex: UInt32) -> NSColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return NSColor(srgbRed: r, green: g, blue: b, alpha: 1.0)
  }

  private static func coloredSidebarIcon(
    _ symbolNames: [String],
    topColor: NSColor,
    bottomColor: NSColor,
    pointSize: CGFloat
  ) -> NSImage {
    let canvasSize = NSSize(width: 24, height: 24)
    let badgeImage = NSImage(size: canvasSize, flipped: false) { _ in
      let badgeRect = NSRect(x: 1, y: 1, width: 22, height: 22)
      let path = NSBezierPath(roundedRect: badgeRect, xRadius: 5.5, yRadius: 5.5)

      if let gradient = NSGradient(starting: topColor, ending: bottomColor) {
        gradient.draw(in: path, angle: -90)
      } else {
        topColor.setFill()
        path.fill()
      }

      NSGraphicsContext.saveGraphicsState()
      path.addClip()
      NSColor.white.withAlphaComponent(0.22).setStroke()
      path.lineWidth = 1.0
      path.stroke()
      NSGraphicsContext.restoreGraphicsState()

      let baseConfig = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
      let config = baseConfig.applying(NSImage.SymbolConfiguration(hierarchicalColor: .white))
      if let symbol = NSImage.sf(symbolNames, withConfiguration: config) {
        let finalSymbol = symbol.isTemplate ? symbol.tinted(.white) : symbol
        let symSize = finalSymbol.size
        let origin = NSPoint(
          x: badgeRect.midX - symSize.width / 2,
          y: badgeRect.midY - symSize.height / 2
        )
        finalSymbol.draw(
          in: NSRect(origin: origin, size: symSize),
          from: .zero,
          operation: .sourceOver,
          fraction: 1.0
        )
      }
      return true
    }
    badgeImage.isTemplate = false
    return badgeImage
  }

  static var corderRadius: CGFloat = {
    if #available(macOS 26, *) {
      12
    } else {
      4
    }
  }()

  lazy var builtSections: [SettingsSection] = {
    content()
  }()

  var labeledViews: [String: NSView] = [:]

  func pageLoaded() {}

  final func getView() -> NSView {
    let view = makeContentView()

    let containerView = NSView()
    containerView.translatesAutoresizingMaskIntoConstraints = false
    containerView.addSubview(view)
    view.padding(.horizontal(4), .bottom(8), .top, from: containerView)
    return containerView
  }

  func content() -> [SettingsSection] {
    return []
  }

  final func section(label: String? = nil, @SettingsSectionBuilder _ containers: () -> [SettingsContainer]) -> SettingsSection {
    SettingsSection(label: label, spacing: sectionSpacing, containers())
  }

  final func sections(@SettingsViewsBuilder _ sections: () -> [SettingsSection]) -> [SettingsSection] {
    sections()
  }

  private func makeContentView() -> NSView {
    let views = builtSections.map {
      let view = $0.makeView()
      if let label = $0.label {
        labeledViews[label] = view
      }
      return view
    }
    let stackView = NSStackView(views: views)
    stackView.translatesAutoresizingMaskIntoConstraints = false
    stackView.orientation = .vertical
    stackView.spacing = self.sectionSpacing
    views.forEach {
      $0.padding(.horizontal, from: stackView)
      stackView.setVisibilityPriority(.mustHold, for: $0)
    }
    return stackView
  }

  func registerSearchEntries() {
    let context = SettingsSearch.Context(page: identifier, section: nil, parent: nil)
    builtSections.forEach { $0.registerSearchEntry(context: context) }
  }

  func setControlsEnabled(in view: NSView, enabled: Bool, skipping skippedView: NSView?) {
    guard view !== skippedView else { return }
    if let control = view as? NSControl {
      control.isEnabled = enabled
    }
    view.subviews.forEach { setControlsEnabled(in: $0, enabled: enabled, skipping: skippedView) }
  }

}


class SettingsSection: SettingsContainer {
  lazy var itemID = SettingsContainerUUID.next()
  let spacing: CGFloat
  var titleKey: SettingsLocalization.Key?
  let children: [SettingsContainer]
  let label: String?

  init(titleKey: SettingsLocalization.Key? = nil, label: String? = nil, spacing: CGFloat, _ children: [SettingsContainer]) {
    self.spacing = spacing
    self.titleKey = titleKey
    self.children = children
    self.label = label

    if self.titleKey == nil,
       let firstList = children.first as? SettingsList,
       let titleKey = firstList.titleKey
    {
      self.titleKey = titleKey
      firstList.titleKey = nil
    }
  }

  func getChildren() -> [any SettingsContainer] {
    children
  }

  func makeView() -> NSView {
    let view = View()
    let childViews = children.map { $0.makeView() }
    let stackView = NSStackView(views: childViews)
    stackView.translatesAutoresizingMaskIntoConstraints = false
    stackView.orientation = .vertical
    stackView.spacing = spacing
    childViews.forEach {
      $0.padding(.horizontal, from: stackView)
      stackView.setVisibilityPriority(.mustHold, for: $0)
    }
    view.addSubview(stackView)

    if let titleKey {
      let title = ui.localized(titleKey)
      view.sectionTitle = title
      let titleField = NSTextField(labelWithString: title)
      titleField.font = NSFont.systemFont(ofSize: 14, weight: .bold)
      titleField.translatesAutoresizingMaskIntoConstraints = false
      titleField.textColor = NSColor.secondaryLabelColor
      view.titleField = titleField
      view.addSubview(titleField)
      titleField.padding(.top, .leading(16), .trailing(8), from: view)
      stackView.spacing(.top(12), to: titleField).padding(.leading, .trailing, .bottom, from: view)
    } else {
      stackView.padding(.all, from: view)
    }

    return view
  }

  func registerSearchEntry(context: SettingsSearch.Context) {
    let context = context.with(section: titleKey.map { ui.localized($0) })
    return children.forEach { $0.registerSearchEntry(context: context) }
  }

  class View: NSView {
    var sectionTitle: String?
    var titleField: NSTextField?
  }
}


class SettingsList: SettingsContainer {
  lazy var itemID = SettingsContainerUUID.next()
  var titleKey: SettingsLocalization.Key?
  var items: [SettingsItem.Base]
  var horizontalPadding: CGFloat { 8 }

  static private let SMALL_TITLE = false

  init(title: SettingsLocalization.Key? = nil, _ items: [SettingsItem.Base]? = nil) {
    self.titleKey = title
    self.items = items ?? []
  }

  convenience init(title: SettingsLocalization.Key? = nil, @SettingsItemsBuilder _ items: () -> [SettingsItem.Base]) {
    self.init(title: title, items())
  }

  func getChildren() -> [any SettingsContainer] {
    items
  }

  func makeView() -> NSView {
    let listView = makeListView()
    let container = ContainerView(listView: listView)
    container.addSubview(listView)

    guard let titleKey else {
      listView.padding(.vertical, .horizontal(horizontalPadding), from: container)
      return container
    }

    let title = ui.localized(titleKey)
    let titleField = NSTextField(labelWithString: SettingsList.SMALL_TITLE ? title.localizedUppercase : title)
    titleField.font = SettingsList.SMALL_TITLE ?
      NSFont.systemFont(ofSize: NSFont.smallSystemFontSize, weight: .bold) :
      NSFont.systemFont(ofSize: 14, weight: .bold)
    titleField.translatesAutoresizingMaskIntoConstraints = false
    titleField.textColor = NSColor.secondaryLabelColor
    container.titleField = titleField
    container.addSubview(titleField)
    titleField.padding(.top, .leading(16), .trailing(8), from: container)
    listView.spacing(.top(SettingsList.SMALL_TITLE ? 8 : 12), to: titleField)
    listView.padding(.bottom, .horizontal(8), from: container)
    return container
  }

  func registerSearchEntry(context: SettingsSearch.Context) {
    items.forEach { $0.registerSearchEntry(context: context) }
  }

  func makeListView() -> View {
    let listView = View()
    addItems(to: listView)
    return listView
  }

  func addItems(to listView: View) {
    items.forEach {
      $0.isFirstItem = false
      $0.isLastItem = false
    }
    items.first?.isFirstItem = true
    items.last?.isLastItem = true

    let itemViews = items.map { item -> NSView in
      item.makeView()
    }
    itemViews.forEach {
      listView.contentView!.addSubview($0)
      $0.padding(.horizontal, from: listView.contentView)
    }
    itemViews.first?.padding(.top(0), from: listView.contentView)
    itemViews.last?.padding(.bottom, from: listView.contentView)
    zip(itemViews.dropFirst(), itemViews.dropLast()).forEach { (bottomItem, topItem) in
      bottomItem.spacing(.top, to: topItem)
      let separator = NSBox()
      separator.translatesAutoresizingMaskIntoConstraints = false
      separator.boxType = .separator
      separator.titlePosition = .noTitle
      listView.contentView!.addSubview(separator)
      separator.padding(.bottom, .leading(36), .trailing, from: topItem)
    }
  }

  /// A container view for displaying the list with a title.
  class ContainerView: NSView {
    let listView: SettingsList.View
    var titleField: NSTextField?

    init(listView: SettingsList.View) {
      self.listView = listView
      super.init(frame: NSRect())
      self.translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) {
      fatalError("init(coder:) has not been implemented")
    }
  }

  class View: NSBox {
    init() {
      super.init(frame: NSRect())
      self.translatesAutoresizingMaskIntoConstraints = false
      self.titlePosition = .noTitle
      self.contentViewMargins = NSSize(width: 0, height: 0)

      if #available(macOS 26, *) {
        self.boxType = .custom
        self.cornerRadius = SettingsPage.corderRadius
      }
    }

    required init?(coder: NSCoder) {
      fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
      guard window != nil else { return }
      viewDidChangeEffectiveAppearance()
    }

    override func viewDidChangeEffectiveAppearance() {
      if #available(macOS 26, *) {
        if effectiveAppearance.isDark {
          self.borderColor = .separatorColor
          self.fillColor = .underPageBackgroundColor
        } else {
          self.borderColor = .black.withAlphaComponent(0.05)
          self.fillColor = .black.withAlphaComponent(0.02)
        }
      }
    }
  }
}


class SettingsSubList: SettingsList {
  static let indent: CGFloat = 28
  override var horizontalPadding: CGFloat { 0 }

  override func makeListView() -> View {
    items.forEach { $0.controlSize = .small }

    let listView = View()
    addItems(to: listView)

    let separator = NSBox()
    separator.translatesAutoresizingMaskIntoConstraints = false
    separator.boxType = .separator
    separator.titlePosition = .noTitle
    listView.contentView!.addSubview(separator)
    separator.padding(.top, .leading(36), .trailing, from: listView.contentView)
    return listView
  }

  class View: SettingsList.View {
    override init() {
      super.init()
      self.fillColor = .clear
      self.boxType = .custom
      self.borderWidth = 0
    }

    required init?(coder: NSCoder) {
      fatalError("init(coder:) has not been implemented")
    }

    override func viewDidChangeEffectiveAppearance() {
      return
    }
  }
}
