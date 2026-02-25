//
//  ViewController.swift
//  BayerFilterDemo
//
//  Created by Alexandr Rassokhin on 25.02.2026.
//

import UIKit

class ViewController: UIViewController {
    
    private let originalImageViewer = ImageViewer()
    private let debayeredImageViewer = ImageViewer()
    private let bayeredImageViewer = ImageViewer()
    
    private let imageViewersStack: UIStackView = {
        let stackView = UIStackView()
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .vertical
        stackView.distribution = .fillEqually
        return stackView
    }()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        setupViews()
        
        let testImage = UIImage(named: "test_image")!
    
        let bayerFilterService = BayerFilterService()
        let bayeredImage = bayerFilterService.makeBayerFilterImage(originalImage: testImage.cgImage!)
        let debayeredImage = bayerFilterService.debayerImage(bayeredImage)
        
        originalImageViewer.image = testImage
        bayeredImageViewer.image = UIImage(cgImage: bayeredImage)
        debayeredImageViewer.image = UIImage(cgImage: debayeredImage)
    }
    
    private func setupViews() {
        view.backgroundColor = .black
        
        view.addSubview(imageViewersStack)
        
        imageViewersStack.addArrangedSubview(originalImageViewer)
        imageViewersStack.addArrangedSubview(debayeredImageViewer)
        imageViewersStack.addArrangedSubview(bayeredImageViewer)
        
        NSLayoutConstraint.activate([
            imageViewersStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            imageViewersStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            imageViewersStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            imageViewersStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])
    }
}

