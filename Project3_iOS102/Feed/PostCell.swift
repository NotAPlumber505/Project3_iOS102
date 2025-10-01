//
//  PostCell.swift
//  lab-insta-parse
//
//  Created by Charlie Hieger on 11/3/22.
//

import UIKit
import Alamofire
import AlamofireImage
import ParseSwift

protocol PostCellDelegate: AnyObject {
    func postCellDidTapComment(_ cell: PostCell, post: Post)
}

class PostCell: UITableViewCell {

    
    @IBOutlet private weak var usernameLabel: UILabel!
    @IBOutlet private weak var postImageView: UIImageView!
    @IBOutlet private weak var captionLabel: UILabel!
    @IBOutlet private weak var dateLabel: UILabel!
    @IBOutlet private weak var blurView: UIVisualEffectView!
    @IBOutlet private weak var commentButton: UIButton!
    @IBOutlet private weak var commentLabel: UILabel!

    private var imageDataRequest: DataRequest?
    private var currentPost: Post?

    weak var delegate: PostCellDelegate?
    
    @IBAction func onCommentTapped(_ sender: Any) {
        if let post = currentPost {
            delegate?.postCellDidTapComment(self, post: post)
        }
    }

    struct TimeConstants {
        static let hoursInDay = 24
        static let secondsInDay: TimeInterval = 24 * 60 * 60
    }

    func configure(with post: Post) {
        self.currentPost = post

        // Username
        usernameLabel.text = post.user?.username ?? "Unknown User"

        // Caption
        captionLabel.text = post.caption

        // Date
        if let date = post.createdAt {
            dateLabel.text = DateFormatter.postFormatter.string(from: date)
        }

        // Image loading
        if let imageFile = post.imageFile, let imageUrl = imageFile.url {
            imageDataRequest = AF.request(imageUrl).responseImage { [weak self] response in
                switch response.result {
                case .success(let image):
                    self?.postImageView.image = image
                case .failure(let error):
                    print("❌ Error fetching image: \(error.localizedDescription)")
                    self?.postImageView.image = UIImage(systemName: "photo")
                }
            }
        } else {
            postImageView.image = UIImage(systemName: "photo")
        }

        // Blur logic
        if let currentUser = User.current,
           let lastPostedDate = currentUser.lastPostedDate,
           let postCreatedDate = post.createdAt,
           let diffHours = Calendar.current.dateComponents([.hour], from: postCreatedDate, to: lastPostedDate).hour {
            blurView.isHidden = abs(diffHours) < TimeConstants.hoursInDay
        } else {
            blurView.isHidden = false
        }

        // Load latest comment
        loadLatestComment(for: post)
    }

    private func loadLatestComment(for post: Post) {
        guard let postObjectId = post.objectId else { return }

        let postPointer = Post(objectId: postObjectId)

        guard let query = try? Comment.query("post" == postPointer)
            .include("user")
            .order([.descending("createdAt")])
            .limit(1) else {
                print("❌ Failed to create comment query.")
                return
        }

        query.find { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let comments):
                    if let latest = comments.first,
                       let username = latest.user?.username,
                       let text = latest.text {
                        self?.commentLabel.text = "\(username): \(text)"
                        self?.commentLabel.isHidden = false
                    } else {
                        self?.commentLabel.text = "No comments yet"
                        self?.commentLabel.isHidden = true
                    }
                case .failure(let error):
                    print("❌ Error fetching comments: \(error.localizedDescription)")
                    self?.commentLabel.text = "Error loading comment"
                    self?.commentLabel.isHidden = false
                }
            }
        }
    }

    @IBAction func commentButtonTapped(_ sender: UIButton) {
        if let post = currentPost {
            delegate?.postCellDidTapComment(self, post: post)
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageDataRequest?.cancel()
        postImageView.image = nil
        commentLabel.text = nil
        commentLabel.isHidden = true
    }
}

