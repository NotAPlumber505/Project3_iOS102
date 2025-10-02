//
//  FeedViewController.swift
//  lab-insta-parse
//
//  Created by Charlie Hieger on 11/1/22.
//

import UIKit

// TODO: P1 1 - Import Parse Swift
import ParseSwift
import Foundation
class FeedViewController: UIViewController {

    @IBOutlet weak var tableView: UITableView!
    private let refreshControl = UIRefreshControl()

    private var posts = [Post]() {
        didSet {
            // Reload table view data any time the posts variable gets updated.
            tableView.reloadData()
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        tableView.delegate = self
        tableView.dataSource = self
        tableView.allowsSelection = false

        tableView.refreshControl = refreshControl
        refreshControl.addTarget(self, action: #selector(onPullToRefresh), for: .valueChanged)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        queryPosts()
    }
    
    func showAlert(title: String = "Error", description: String) {
        let alert = UIAlertController(title: title, message: description, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    private func queryPosts(completion: (() -> Void)? = nil) {
        // TODO: Pt 1 - Query Posts
        // https://github.com/parse-community/Parse-Swift/blob/3d4bb13acd7496a49b259e541928ad493219d363/ParseSwift.playground/Pages/2%20-%20Finding%20Objects.xcplaygroundpage/Contents.swift#L66

        // 1. Create a query to fetch Posts
        // 2. Any properties that are Parse objects are stored by reference in Parse DB and as such need to explicitly use `include_:)` to be included in query results.
        // 3. Sort the posts by descending order based on the created at date
        // 4. TODO: Pt 2 - Only include results created yesterday onwards
        // 5. TODO: Pt 2 - Limit max number of returned posts
        
        // Get the date for yesterday. Adding (-1) day is equivalent to subtracting a day.
        // NOTE: `Date()` is the date and time of "right now".
        
        guard let currentUser = User.current else {
            showAlert(description: "User not logged in.")
            completion?()
            return
        }

        // Check if the user has uploaded a post
        guard currentUser.hasUploadedPhoto == true else {
            self.posts = [] // Clear feed
            showAlert(title: "Upload Required", description: "Upload a photo to unlock the feed.")
            completion?()
            return
        }
        
        let yesterdayDate = Calendar.current.date(byAdding: .day, value: (-1), to: Date())!
                           
        let query = Post.query()
            .include("user")
            .order([.descending("createdAt")])
            .where("createdAt" >= yesterdayDate) // <- Only include results created yesterday onwards
            .limit(10) // <- Limit max number of returned posts to 10

        // Find and return posts that meet query criteria (async)
        query.find { [weak self] result in
            switch result {
            case .success(let posts):
                // Update the local posts property with fetched posts
                print("Fetched posts: \(posts)")
                for p in posts {
                            print("Post \(p.objectId ?? "") user: \(String(describing: p.user?.username))")
                        }
                self?.posts = posts
                guard let self = self else { return }

                // Filter based on user's last post date
                if let userLastPostDate = currentUser.lastPostedDate {
                    let filtered = posts.filter { post in
                    guard let postDate = post.createdAt else { return false }
                    let timeDiff = abs(postDate.timeIntervalSince(userLastPostDate))
                    return timeDiff <= TimeConstants.secondsInDay
                }

                self.posts = filtered
                } else {
                    self.posts = []
                    self.showAlert(description: "No recent post data available.")
                }
                
            case .failure(let error):
                print("❌ Post fetch error: \(error)")
                self?.showAlert(description: error.localizedDescription)
            }

            // Call the completion handler (regardless of error or success, this will signal the query finished)
            // This is used to tell the pull-to-refresh control to stop refresshing
            completion?()
        }
    }

    @IBAction func onLogOutTapped(_ sender: Any) {
        showConfirmLogoutAlert()
    }

    @objc private func onPullToRefresh() {
        refreshControl.beginRefreshing()
        queryPosts { [weak self] in
            self?.refreshControl.endRefreshing()
        }
    }

    private func showConfirmLogoutAlert() {
        let alertController = UIAlertController(title: "Log out of \(User.current?.username ?? "current account")?", message: nil, preferredStyle: .alert)
        let logOutAction = UIAlertAction(title: "Log out", style: .destructive) { _ in
            NotificationCenter.default.post(name: Notification.Name("logout"), object: nil)
        }
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel)
        alertController.addAction(logOutAction)
        alertController.addAction(cancelAction)
        present(alertController, animated: true)
    }
}

// MARK: - UITableViewDataSource
extension FeedViewController: UITableViewDataSource {
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        posts.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "PostCell", for: indexPath) as? PostCell else {
            return UITableViewCell()
        }
        let post = posts[indexPath.row]
        cell.configure(with: post)
        cell.delegate = self // ✅ Set delegate for comment handling
        return cell
    }
}

// MARK: - UITableViewDelegate
extension FeedViewController: UITableViewDelegate {
}

// MARK: - PostCellDelegate
extension FeedViewController: PostCellDelegate {
    
    func postCellDidTapComment(_ cell: PostCell, post: Post) {
        print("🗨️ Delegate got tap for post \(post.objectId ?? "nil")")
        let alert = UIAlertController(title: "Add Comment", message: nil, preferredStyle: .alert)
        alert.addTextField { textField in
            textField.placeholder = "Enter your comment..."
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))

        alert.addAction(UIAlertAction(title: "Post", style: .default) { _ in
            guard let text = alert.textFields?.first?.text, !text.isEmpty else { return }

            var comment = Comment()
            comment.user = User.current
            comment.post = post
            comment.text = text
            
            comment.save { result in
                switch result {
                case .success:
                    print("✅ Comment saved")
                    self.queryPosts() // 🔁 Refresh feed to update comment
                case .failure(let error):
                    self.showAlert(title: "Error", description: error.localizedDescription)
                }
            }
        })

        present(alert, animated: true)
    }
}
