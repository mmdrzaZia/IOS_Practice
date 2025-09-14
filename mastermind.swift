import Foundation

// Base URL for the API
let baseURL = URL(string: "https://mastermind.darkube.app")!

// Function to create a new game
func createGame(completion: @escaping (Result<String, Error>) -> Void) {
    var request = URLRequest(url: baseURL.appendingPathComponent("/game"))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    
    let task = URLSession.shared.dataTask(with: request) { data, response, error in
        if let error = error {
            completion(.failure(error))
            return
        }
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            completion(.failure(NSError(domain: "APIError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to create game"])))
            return
        }
        
        guard let data = data else {
            completion(.failure(NSError(domain: "APIError", code: -1, userInfo: [NSLocalizedDescriptionKey: "No data received"])))
            return
        }
        
        do {
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: String],
               let gameID = json["game_id"] {
                completion(.success(gameID))
            } else {
                completion(.failure(NSError(domain: "APIError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid response format"])))
            }
        } catch {
            completion(.failure(error))
        }
    }
    task.resume()
}

// Function to submit a guess
func submitGuess(gameID: String, guess: String, completion: @escaping (Result<(Int, Int), Error>) -> Void) {
    var request = URLRequest(url: baseURL.appendingPathComponent("/guess"))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    
    let body: [String: String] = ["game_id": gameID, "guess": guess]
    do {
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
    } catch {
        completion(.failure(error))
        return
    }
    
    let task = URLSession.shared.dataTask(with: request) { data, response, error in
        if let error = error {
            completion(.failure(error))
            return
        }
        
        guard let httpResponse = response as? HTTPURLResponse else {
            completion(.failure(NSError(domain: "APIError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid response"])))
            return
        }
        
        if httpResponse.statusCode != 200 {
            let errorMessage: String
            if let data = data, let json = try? JSONSerialization.jsonObject(with: data) as? [String: String], let err = json["error"] {
                errorMessage = err
            } else {
                errorMessage = "HTTP Error \(httpResponse.statusCode)"
            }
            completion(.failure(NSError(domain: "APIError", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorMessage])))
            return
        }
        
        guard let data = data else {
            completion(.failure(NSError(domain: "APIError", code: -1, userInfo: [NSLocalizedDescriptionKey: "No data received"])))
            return
        }
        
        do {
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Int],
               let black = json["black"],
               let white = json["white"] {
                completion(.success((black, white)))
            } else {
                completion(.failure(NSError(domain: "APIError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid response format"])))
            }
        } catch {
            completion(.failure(error))
        }
    }
    task.resume()
}

// Function to delete a game (optional, called on exit or win)
func deleteGame(gameID: String, completion: @escaping (Result<Void, Error>) -> Void) {
    var request = URLRequest(url: baseURL.appendingPathComponent("/game/\(gameID)"))
    request.httpMethod = "DELETE"
    
    let task = URLSession.shared.dataTask(with: request) { _, response, error in
        if let error = error {
            completion(.failure(error))
            return
        }
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 204 else {
            completion(.failure(NSError(domain: "APIError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to delete game"])))
            return
        }
        
        completion(.success(()))
    }
    task.resume()
}

// Validate guess: 4 digits, each 1-6
func isValidGuess(_ guess: String) -> Bool {
    guard guess.count == 4 else { return false }
    return guess.allSatisfy { char in
        if let digit = Int(String(char)), digit >= 1 && digit <= 6 {
            return true
        }
        return false
    }
}

// Main game loop
func main() {
    print("Welcome to Mastermind!")
    print("Guess a 4-digit code (each digit 1-6). Enter 'exit' to quit.")
    
    createGame { result in
        switch result {
        case .success(let gameID):
            print("New game started with ID: \(gameID)")
            gameLoop(gameID: gameID)
        case .failure(let error):
            print("Error creating game: \(error.localizedDescription)")
            exit(1)
        }
    }
    
    // Keep the program running
    dispatchMain()
}

// Recursive game loop
func gameLoop(gameID: String) {
    print("Enter your guess (e.g., 1234) or 'exit':")
    if let input = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        if input == "exit" {
            deleteGame(gameID: gameID) { _ in
                print("Game ended.")
                exit(0)
            }
            return
        }
        
        if !isValidGuess(input) {
            print("Invalid guess. Must be 4 digits, each 1-6.")
            gameLoop(gameID: gameID)
            return
        }
        
        submitGuess(gameID: gameID, guess: input) { result in
            switch result {
            case .success(let (black, white)):
                print("Feedback: \(black)B \(white)W")
                if black == 4 {
                    print("Congratulations! You guessed the code.")
                    deleteGame(gameID: gameID) { _ in
                        exit(0)
                    }
                } else {
                    gameLoop(gameID: gameID)
                }
            case .failure(let error):
                print("Error submitting guess: \(error.localizedDescription)")
                gameLoop(gameID: gameID)
            }
        }
    }
}

main()