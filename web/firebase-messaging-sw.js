importScripts(
    "https://www.gstatic.com/firebasejs/10.7.0/firebase-app-compat.js"
);

importScripts(
    "https://www.gstatic.com/firebasejs/10.7.0/firebase-messaging-compat.js"
);

// Initialize the same Firebase project as RoomRadar
firebase.initializeApp({

    apiKey: "AIzaSyASYQ64ul6KHXeLYA9dDoeYzG5ea2ZjE4c",

    authDomain: "roomradar-48c41.firebaseapp.com",

    projectId: "roomradar-48c41",

    storageBucket: "roomradar-48c41.firebasestorage.app",

    messagingSenderId: "729602980006",

    appId: "1:729602980006:web:b07a2571f876c6929cdc67"

});

// Initialize background Firebase Messaging
const messaging = firebase.messaging();

console.log(
    "RoomRadar Firebase Messaging Worker Initialized"
);