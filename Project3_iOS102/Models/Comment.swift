//
//  Comment.swift
//  Project3_iOS102
//
//  Created by Mario Casas on 9/30/25.
//

import Foundation
import ParseSwift

struct Comment: ParseObject {
    var objectId: String?
    var createdAt: Date?
    var updatedAt: Date?
    var ACL: ParseACL?
    var originalData: Data?

    var user: User?
    var post: Post?
    var text: String?
}
