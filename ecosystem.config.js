// /root/Lousin/LousinApp.exe/ecosystem.config.js
module.exports = {
  apps: [
    {
      name: "lousin-app",
      cwd: "/root/Lousin/DeployLousin/",
      script: "./start.sh",
      env: {
        NODE_ENV: "production",
        NEXT_PUBLIC_API_BASE_URL: "https://api.lous.in"
      }
    }
  ]
};
