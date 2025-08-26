import UIKit

// MARK: - App + Scene
@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default", sessionRole: connectingSceneSession.role)
    }
}

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let win = UIWindow(windowScene: ws)
        win.rootViewController = SplitRootViewController()
        window = win
        win.makeKeyAndVisible()
    }
}

// MARK: - Split
final class SplitRootViewController: UISplitViewController {
    init() {
        super.init(style: .doubleColumn)
        preferredDisplayMode = .oneBesideSecondary
        preferredPrimaryColumnWidthFraction = 0.33
        if #available(iOS 14.0, *) { primaryBackgroundStyle = .sidebar }
        let primary = UINavigationController(rootViewController: PrimaryTableViewController())
        let secondary = UINavigationController(rootViewController: SecondaryListViewController())
        viewControllers = [primary, secondary]
        showsSecondaryOnlyButton = true
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

// MARK: - Primary (left)
final class PrimaryTableViewController: UITableViewController {
    init() { super.init(style: .insetGrouped); title = "Primary" }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { 12 }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "cell")
        cell.textLabel?.text = "Item \(indexPath.row)"
        cell.detailTextLabel?.text = "Primary column"
        cell.accessoryType = .disclosureIndicator
        return cell
    }
}

// MARK: - Secondary (right, toggle repro)
final class SecondaryListViewController: UIViewController, UICollectionViewDelegate, UICollectionViewDataSource {

    enum Appearance: Int, CaseIterable {
        case plain, grouped, insetGrouped
        var title: String { ["Plain","Grouped","InsetGrp"][rawValue] }
        var config: UICollectionLayoutListConfiguration {
            switch self {
            case .plain:        return .init(appearance: .plain)
            case .grouped:      return .init(appearance: .grouped)
            case .insetGrouped: return .init(appearance: .insetGrouped)
            }
        }
    }

    private var collectionView: UICollectionView!
    private var items = (0..<40).map { "Row \($0)" }
    private var currentAppearance: Appearance = .plain
    private var enableLeading = true
    private var enableTrailing = true

    private let appearanceControl = UISegmentedControl(items: Appearance.allCases.map { $0.title })
    private let leadingSwitch = UISwitch()
    private let trailingSwitch = UISwitch()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Secondary"
        view.backgroundColor = .systemBackground

        // Toolbar with toggles
        appearanceControl.selectedSegmentIndex = currentAppearance.rawValue
        appearanceControl.addTarget(self, action: #selector(changeAppearance), for: .valueChanged)

        leadingSwitch.isOn = enableLeading
        trailingSwitch.isOn = enableTrailing
        leadingSwitch.addTarget(self, action: #selector(toggleLeading), for: .valueChanged)
        trailingSwitch.addTarget(self, action: #selector(toggleTrailing), for: .valueChanged)

        let leadingItem = UIBarButtonItem(customView: labeledStack(label: "Leading", control: leadingSwitch))
        let trailingItem = UIBarButtonItem(customView: labeledStack(label: "Trailing", control: trailingSwitch))
        navigationItem.titleView = appearanceControl
        navigationItem.rightBarButtonItems = [trailingItem, leadingItem]

        // Collection view
        collectionView = UICollectionView(frame: view.bounds, collectionViewLayout: makeLayout())
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collectionView.backgroundColor = .systemBackground
        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.register(UICollectionViewListCell.self, forCellWithReuseIdentifier: "cell")
        view.addSubview(collectionView)

        let collapsed = splitViewController?.isCollapsed ?? false
        let hsc = traitCollection.horizontalSizeClass
        let dir = UIView.userInterfaceLayoutDirection(for: view.semanticContentAttribute)
        print("[ENV] collapsed=\(collapsed) HSC=\(hsc) dir=\(dir)")
    }

    private func labeledStack(label: String, control: UIControl) -> UIStackView {
        let l = UILabel(); l.text = label; l.font = .systemFont(ofSize: 13, weight: .regular)
        let s = UIStackView(arrangedSubviews: [l, control])
        s.axis = .horizontal; s.spacing = 6
        return s
    }

    @objc private func changeAppearance() {
        currentAppearance = Appearance(rawValue: appearanceControl.selectedSegmentIndex) ?? .plain
        collectionView.setCollectionViewLayout(makeLayout(), animated: false)
        collectionView.reloadData()
        print("[APPEARANCE] \(currentAppearance.title)")
    }

    @objc private func toggleLeading()  { enableLeading = leadingSwitch.isOn;  collectionView.setCollectionViewLayout(makeLayout(), animated: false) }
    @objc private func toggleTrailing() { enableTrailing = trailingSwitch.isOn; collectionView.setCollectionViewLayout(makeLayout(), animated: false) }

    private func makeLayout() -> UICollectionViewLayout {
        var cfg = currentAppearance.config
        cfg.showsSeparators = true
        cfg.headerMode = .none

        // Trailing provider (enable/disable)
        cfg.trailingSwipeActionsConfigurationProvider = enableTrailing ? { _ in
            // single wide title to accent overshoot on .plain/.grouped
            let del = UIContextualAction(style: .destructive, title: "Delete") { _,_,done in done(true) }
            let s = UISwipeActionsConfiguration(actions: [del])
            s.performsFirstActionWithFullSwipe = false
            return s
        } : nil

        // Leading provider (enable/disable; control path)
        cfg.leadingSwipeActionsConfigurationProvider = enableLeading ? { _ in
            let read = UIContextualAction(style: .normal, title: "Read") { _,_,done in done(true) }
            read.backgroundColor = .systemGreen
            let s = UISwipeActionsConfiguration(actions: [read])
            s.performsFirstActionWithFullSwipe = false
            return s
        } : nil

        return UICollectionViewCompositionalLayout.list(using: cfg)
    }

    // MARK: Data Source
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { items.count }
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "cell", for: indexPath) as! UICollectionViewListCell
        var content = UIListContentConfiguration.subtitleCell()
        content.text = items[indexPath.item]
        content.secondaryText = "Swipe trailing to test"
        content.prefersSideBySideTextAndSecondaryText = false
        cell.contentConfiguration = content
        return cell
    }
}
