//
//  TweakViewController.swift
//  Copyright © 2026 Jason Fieldman.
//

#if canImport(UIKit) && !os(watchOS)

import UIKit

public final class TweakViewController: UIViewController {
    private var tableView: UITableView!
    private var tableCoordinates: [TweakCoordinate.Table] = []

    override public func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadTableCoordinates()
    }

    private func setupUI() {
        title = "Tweaks"
        tableView = UITableView(frame: view.bounds, style: .plain)
        tableView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tableView.delegate = self
        tableView.dataSource = self
        view.addSubview(tableView)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "TweakCell")

        let menuButton = UIBarButtonItem(
            image: UIImage(systemName: "gearshape.2.fill"),
            style: .plain,
            target: nil,
            action: nil
        )
        menuButton.menu = UIMenu(children: [
            UIAction(title: "Reset All Tweaks", image: UIImage(systemName: "arrow.clockwise")) { [unowned self] _ in
                let alert = UIAlertController(
                    title: "Reset All Tweaks",
                    message: "Are you sure you want to reset all tweaks?",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
                alert.addAction(UIAlertAction(title: "Reset", style: .destructive) { [unowned self] _ in
                    TweakRepository.shared.reset()
                    loadTableCoordinates()
                })
                present(alert, animated: true)
            },
        ])
        navigationItem.rightBarButtonItem = menuButton
    }

    private func loadTableCoordinates() {
        let uniqueTables = Set(TweakRepository.shared.allCoordinates().map(\.table))
        tableCoordinates = Array(uniqueTables).sorted { $0.table < $1.table }
        tableView.reloadData()
    }
}

extension TweakViewController: UITableViewDataSource, UITableViewDelegate {
    public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        tableCoordinates.count
    }

    public func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "TweakCell", for: indexPath)
        let tableCoordinate = tableCoordinates[indexPath.row]
        cell.textLabel?.text = tableCoordinate.table
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let tableCoordinate = tableCoordinates[indexPath.row]
        let tweakFeaturesVC = TweakFeaturesViewController(tableCoordinate: tableCoordinate)
        navigationController?.pushViewController(tweakFeaturesVC, animated: true)
        tableView.deselectRow(at: indexPath, animated: true)
    }
}

#endif
